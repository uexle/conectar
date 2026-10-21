import { expect, mock, test } from 'claude-code/testing'

const issue = (n: number, lane = '') => ({ issue: n, title: `Issue ${n}`, url: `https://github.com/uexle/projeto-api/issues/${n}`, lane })

const BOARD = {
  at: '2026-10-21T12:05:59-03:00',
  owner: [
    { ...issue(201, 'dominio'), kind: 'merge', title: 'Add the thing', pr: 205, checks: 'pass', would_auto: 'no', human_reasons: ['auth'] },
    { ...issue(198), kind: 'question', title: 'Paginação', question: 'Cursor ou página numerada?' },
    { kind: 'learn', count: 14 },
  ],
  running: [],
  // Fila grande: 9 prontas mostram 6 números e "+3"
  queue: { review: [], revising: [], ready: [1, 2, 3, 4, 5, 6, 7, 8, 9].map(n => issue(n, 'interface')), specifying: [], inbox: [issue(30)] },
  waiting: [{ ...issue(60), blocked_by: [58] }],
  unfinalized: [],
  programs: [{ ...issue(205), open: 10, waiting: 6 }],
  learn_pending: 14,
}

const SITE = { title: 'Belt', isFocused: false, bodyColumns: 48, placement: 'dock', scroll: { offset: 0, bodyRows: 30 }, view: {} }
const PANE = { plugin: 'belt-panel', component: 'Pane', requestId: 'belt-panel', props: SITE } as const
const BAND = {
  plugin: 'belt-panel',
  component: 'AbovePrompt',
  requestId: 'band',
  props: { hasSurvey: false, isWorking: false, maxRows: 3, bodyColumns: 80, scroll: { offset: 0, bodyRows: 3 }, view: {} },
} as const

// O que o engine devolveria numa sessão dentro do repositório da esteira: o digest, a lista de agentes e o resto mudo.
type On = (name: string, fn: (...args: any[]) => unknown) => unknown
function inBeltRepo(on: On, { board = BOARD, agents = [] }: { board?: unknown; agents?: unknown[] } = {}) {
  on('command.register', () => ({ value: { command: 'belt-panel' } }))
  on('tool.register', () => ({ value: { tool: 'mcp__belt-panel__workers' } }))
  on('fs.stat', () => ({ value: { isFile: true, isDirectory: false, size: 1, mtimeMs: 0 } }))
  on('process.run', () => ({ value: { exitCode: 0, stdout: JSON.stringify(board), stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('agent.list', () => ({ value: agents }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.start', (_: unknown, e: { cwd: string }) => ({ cwd: e.cwd }))
  on('ui.render', ($: any, e: any) => {
    const { Text } = $.ui.resolve(e)
    return <Text>engine</Text>
  })
}

test('panel and band draw the board; a big queue is capped; Autorizar fills the prompt', async ($, on) => {
  const filled: string[] = []
  const clock = mock.clock(on)
  inBeltRepo(on)
  on('prompt.fill', (_, e) => {
    filled.push(e.text)
    return { isFilled: true }
  })

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })
    // O texto é nativo nos dois surfaces: quebra de linha é do app, nada vai cortado.
    expect(await ui.find({ type: 'Text', text: /Add the thing/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /CI verde/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /14 issues com aprendizado pendente/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^\+3 mais$/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /10 fatias abertas, 6 à espera/ })).toBeDefined()
    // Fila: uma issue por linha, o número e o título lado a lado.
    expect(await ui.find({ type: 'Text', text: /^Issue 1$/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^Issue 30$/ })).toBeDefined()
    // A dependência fica numa linha própria, abaixo do título; entre dois itens de uma seção há um fio.
    expect(await ui.find({ type: 'Text', text: /^espera #58$/ })).toBeDefined()
    if (surface === 'desktop') expect((await ui.findAll({ type: 'Svg' })).filter(svg => svg.props.alt === '').length).toBe(1)
    else expect((await ui.findAll({ type: 'Text', text: /^─{8,}$/ })).length).toBe(1)
    // Aprendizado vem logo depois do cabeçalho, antes das demais seções.
    const labels = (await ui.findAll({ type: 'Text', text: /^(APRENDIZADO|PARA VOCÊ|EM ANDAMENTO|FILA)/ })).map(t => t.text.replace(/\s+·.*/, ''))
    expect(labels).toEqual(['APRENDIZADO', 'PARA VOCÊ', 'EM ANDAMENTO', 'FILA'])
    if (surface === 'desktop') {
      // Os traços finos são SVG; o resto é texto.
      expect((await ui.findAll({ type: 'Svg' })).some(svg => /Fila por etapa: .*Pronta 9/.test(String(svg.props.alt)))).toBe(true)
    } else {
      expect(await ui.find({ type: 'Svg' })).toBeUndefined()
    }
    await ui.press({ key: 'sec-queue' })
    await clock.advance(500)
    expect(await ui.find({ type: 'Text', text: /^\+3 mais$/ })).toBeUndefined()
    await ui.press({ key: 'sec-queue' })
    await clock.advance(500)
    await ui.press({ key: 'o-201-Autorizar' })
    await ui.unmount()

    const band = await $.ui.mount({ ...BAND, surface })
    expect((await band.find({ type: 'Text', text: /para você/ }))?.text).toMatch(/2 para você · 11 na fila/)
    expect(await band.find({ key: 'open' })).toBeDefined()
    if (surface === 'desktop') expect(await band.find({ type: 'Svg' })).toBeDefined()
    await band.unmount()

    // Estreita, o resumo deixa só pontos e números; o botão mantém o texto.
    const narrow = await $.ui.mount({ ...BAND, props: { ...BAND.props, bodyColumns: 40 }, surface })
    expect((await narrow.find({ type: 'Text', text: /●/ }))?.text).toMatch(/● 2 +11/)
    expect((await narrow.find({ key: 'open' }))?.props.label).toBe('Abrir painel ›')
    await narrow.unmount()
  }
  expect(filled).toEqual(['pode mergear #201', 'pode mergear #201'])
})

test('a running worker shows as a row with a progress bar', async ($, on) => {
  const clock = mock.clock(on)
  inBeltRepo(on, { board: { ...BOARD, owner: [] }, agents: [{ id: 'a1', name: 'w1', type: 'belt-builder', description: '#212 develop', status: 'running' }] })
  on('agent.spawn', () => ({ model: 'claude-sonnet-5-5', agentId: 'a1' }))

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await $.agent.spawn({ prompt: 'p', description: '#212 develop', subagentType: 'belt-builder' })
  await clock.advance(31_000)

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect((await ui.find({ type: 'Text', text: /Ninguém/ }))?.text).toBeUndefined()
    expect(await ui.find({ key: 'w-a1-Ver conversa ↗' })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /construtor · sonnet/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /#212 develop/ })).toBeDefined()
    if (surface === 'desktop') expect((await ui.findAll({ type: 'Svg' })).some(svg => /% do orçamento de tempo/.test(String(svg.props.alt)))).toBe(true)
    else expect(await ui.find({ type: 'Text', text: /─{20}|━/ })).toBeDefined()
    await ui.unmount()
  }
})

test('outside a belt repo /belt-panel only says so, and the supervision tool is not offered', async ($, on) => {
  const registered: string[] = []
  const opened: string[] = []
  on('command.register', () => ({ value: { command: 'belt-panel' } }))
  on('tool.register', (_, e) => {
    registered.push(e.name)
    return { value: { tool: e.name } }
  })
  on('fs.stat', () => {
    throw new Error('ENOENT')
  })
  on('ui.open', (_, e) => {
    opened.push(e.id)
    return { value: { isPlaced: true } }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  const ran = await $.command.run({ command: 'belt-panel', args: '' })

  expect(registered).toEqual([])
  expect(opened).toEqual([])
  expect(JSON.stringify(ran)).toContain('não tem a esteira')
})

test('the band never ends in a dangling separator when a counter is missing', async ($, on) => {
  mock.clock(on)
  inBeltRepo(on, { board: { ...BOARD, owner: [BOARD.owner[0]], waiting: [], queue: { review: [], revising: [], ready: [], specifying: [], inbox: [] } } })
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })

  for (const surface of ['terminal', 'desktop'] as const) {
    const band = await $.ui.mount({ ...BAND, surface })
    expect((await band.find({ type: 'Text', text: /para você/ }))?.text).toBe('1 para você')
    await band.unmount()
  }
})
