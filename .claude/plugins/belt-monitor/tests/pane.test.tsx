import { expect, mock, test } from 'claude-code/testing'

const BOARD = {
  at: '2026-10-21T12:05:59-03:00',
  owner: [
    { kind: 'merge', issue: 201, title: 'Add the thing', url: 'https://github.com/uexle/projeto-api/issues/1', lane: 'dominio', pr: 205, checks: 'pass', would_auto: 'no', human_reasons: ['auth'] },
    { kind: 'learn', count: 14 },
  ],
  running: [],
  queue: { review: [], revising: [], ready: [{ issue: 7, title: 't', url: 'https://github.com/uexle/projeto-api/issues/1', lane: 'interface' }], specifying: [], inbox: [] },
  waiting: [],
  unfinalized: [],
  learn_pending: 14,
}

const PANE = {
  plugin: 'belt-monitor',
  component: 'Pane',
  requestId: 'esteira',
  props: { title: 'Esteira', isFocused: false, bodyColumns: 48, placement: 'dock', scroll: { offset: 0, bodyRows: 30 }, view: {} },
} as const

test('the pane shows the owner decisions and the queue, and Autorizar fills the prompt', async ($, on) => {
  const filled: string[] = []
  const clock = mock.clock(on)
  on('command.register', () => ({ value: { command: 'esteira' } }))
  on('tool.register', () => ({ value: { tool: 'mcp__belt-monitor__workers' } }))
  on('fs.stat', () => ({ value: { isFile: true, isDirectory: false, size: 1, mtimeMs: 0 } }))
  on('process.run', () => ({ value: { exitCode: 0, stdout: JSON.stringify(BOARD), stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('agent.list', () => ({ value: [] }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('prompt.fill', (_, e) => {
    filled.push(e.text)
    return { isFilled: true }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>engine</Text>
  })

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect(await ui.find({ type: 'Text', text: /Add the thing/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /14 aprendizados/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /CI verde/ })).toBeDefined()
    if (surface === 'desktop') expect(await ui.find({ type: 'Svg' })).toBeDefined()
    await ui.press({ key: 'sec-queue' })
    await clock.advance(500)
    expect(await ui.find({ type: 'Text', text: /^Pronta$/ })).toBeUndefined()
    await ui.press({ key: 'sec-queue' })
    await clock.advance(500)
    await ui.press({ key: 'ok-201' })
    await ui.unmount()
  }
  expect(filled).toEqual(['pode mergear #201', 'pode mergear #201'])
})
