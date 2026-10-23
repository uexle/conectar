// Adaptador Claude Code da esteira: painel e faixa para o dono, sensores de supervisão para o líder.
// O processo canônico está em .agents/ (belt-lead.md § Supervisão); aqui só se mede e se mostra.
import { atom, read, update } from 'claude-code'
import type { ElementTable, EngineInterface, Register, RenderSurface } from 'claude-code'

import type { AgentRow, Board, Signal } from '../types'
import type { Actions, Els, Model } from './view'
import { Band, Panel } from './view'
import { emptyStats, failedResult, LIMITS, record, SIGNAL_LABEL, signals } from './watch'

const PANE = 'belt-panel'
const TOOL = 'workers'
const TOOL_FULL = 'mcp__belt-panel__workers'
const BELT = '.agents/scripts/belt.rb'

const board = atom({ plugin: 'belt-panel', key: 'board' } as const, null)
const boardError = atom({ plugin: 'belt-panel', key: 'boardError' } as const, '')
const workers = atom({ plugin: 'belt-panel', key: 'workers' } as const, {})
const agents = atom({ plugin: 'belt-panel', key: 'agents' } as const, [])
const alerted = atom({ plugin: 'belt-panel', key: 'alerted' } as const, [])
const collapsed = atom({ plugin: 'belt-panel', key: 'collapsed' } as const, {})
const models = atom({ plugin: 'belt-panel', key: 'models' } as const, {})

// claude-sonnet-5-5 → sonnet; o que não casar fica como veio.
const shortModel = (id: string) => id.match(/opus|sonnet|haiku|fable/)?.[0] ?? id

const isBeltWorker = (row: AgentRow | undefined) => (row?.type ?? '').startsWith('belt-')
const isLive = (row: AgentRow) => ['pending', 'running', 'waiting', 'idle'].includes(row.status)
const cut = (s: string, n: number) => (s.length > n ? `${s.slice(0, Math.max(1, n - 1))}…` : s)

let isBeltRepo = false
let isRefreshing = false
let lastWakeAt = 0
let pendingRefresh: { cancel: () => void } | undefined

async function refresh($: EngineInterface) {
  if (isRefreshing) return
  isRefreshing = true
  try {
    const run = await $.process.run(['ruby', BELT, 'digest', '--json'], { timeoutMs: 120_000 })
    if (run.exitCode === 0) {
      const data = JSON.parse(run.stdout) as Board
      await update($, board, () => data)
      await update($, boardError, () => '')
    } else {
      await update($, boardError, () => cut(run.stderr.trim().split('\n')[0] ?? `exit ${run.exitCode}`, 200))
    }
  } catch (err) {
    await update($, boardError, () => cut(String(err), 200))
  } finally {
    isRefreshing = false
  }
}

// Comandos que escrevem na fila (claim, set-status, log...) pedem um digest novo logo depois.
function refreshSoon($: EngineInterface) {
  pendingRefresh?.cancel()
  pendingRefresh = $.clock.after(5_000, () => void refresh($))
}

async function listAgents($: EngineInterface): Promise<AgentRow[]> {
  const list = await $.agent.list()
  const known = await read($, models)
  const rows = list.map(a => ({ id: a.id, name: a.name ?? '', type: a.type, description: a.description, status: a.status, model: known[a.id] ?? '' }))
  await update($, agents, () => rows)
  return rows
}

async function report($: EngineInterface, onlyBelt: boolean) {
  const now = await $.clock.now()
  const rows = (await read($, agents)).filter(row => isLive(row) && (!onlyBelt || isBeltWorker(row)))
  const stats = await read($, workers)
  return rows.map(row => {
    const s = stats[row.id]
    return { row, stats: s, signals: s ? signals(s, row, now) : [], minutes: s ? Math.round((now - s.firstAt) / 60_000) : 0 }
  })
}

// Sinal novo de um worker da esteira: avisa o dono e acorda o líder, uma vez por agente e tipo.
async function evaluate($: EngineInterface) {
  const entries = await report($, true)
  const seen = new Set(await read($, alerted))
  const fresh: { row: AgentRow; signal: Signal }[] = []
  for (const { row, signals: list } of entries) {
    for (const signal of list) {
      const key = `${row.id}:${signal.kind}`
      if (!seen.has(key)) fresh.push({ row, signal })
      seen.add(key)
    }
  }
  if (fresh.length === 0) return
  await update($, alerted, () => [...seen].slice(-200))
  const lines = fresh.map(({ row, signal }) =>
    `- ${row.name || row.id} (${row.type}, "${row.description}"): ${SIGNAL_LABEL[signal.kind]} — ${signal.detail}`)
  $.ui.toast(`Belt: ${fresh.length} sinal(is) de supervisão`, { timeoutMs: 8_000 })
  const now = await $.clock.now()
  if (now - lastWakeAt < 120_000) return
  lastWakeAt = now
  void $.prompt.submit({
    text: [
      '[belt-panel] Sinal automático da supervisão: não é mensagem do dono e não autoriza nada.',
      ...lines,
      `Siga .agents/playbooks/belt-lead.md § Supervisão. Detalhes: ${TOOL_FULL}.`,
    ].join('\n'),
  })
}

async function tick($: EngineInterface) {
  const rows = await listAgents($)
  const now = await $.clock.now()
  const ids = new Set(rows.map(row => row.id))
  await update($, workers, all => Object.fromEntries(
    Object.entries(all).filter(([id, s]) => ids.has(id) || now - s.lastAt < 3_600_000)))
  await evaluate($)
}

async function viewModel($: EngineInterface, width: number, onlyBelt: boolean): Promise<Model> {
  const entries = (await report($, onlyBelt)).sort((a, b) => Number(isBeltWorker(b.row)) - Number(isBeltWorker(a.row)))
  return {
    board: await read($, board),
    error: await read($, boardError),
    workers: entries,
    now: await $.clock.now(),
    width,
    collapsed: await read($, collapsed),
  }
}

// O terminal não desenha Svg; a tabela pode responder ao nome mesmo assim, então decide-se pelo surface.
function drawable(table: ElementTable, surface: RenderSurface): Els {
  return surface === 'terminal' || !('Svg' in table) ? { ...table, Svg: undefined } : table
}

function actionsFor($: EngineInterface): Actions {
  return {
    fill: text => void $.prompt.fill({ text, mode: 'replace' }),
    view: agentId => void $.ui.view({ agentId }),
    refresh: () => void refresh($),
    toggle: section => void update($, collapsed, all => ({ ...all, [section]: !all[section] })),
    openPane: () => void $.ui.open({ id: PANE, title: 'Belt' }),
  }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'belt-panel', description: 'Abre o painel Belt: decisões, workers, fila e sinais' })
    try {
      await $.fs.stat(BELT)
      isBeltRepo = true
    } catch {
      isBeltRepo = false
    }
    // Instalado para todas as sessões, o mod só ganha a ferramenta de supervisão onde há esteira.
    if (isBeltRepo) {
      await $.tool.register({
        name: TOOL,
        description: 'Supervisão dos workers da esteira (belt): por subagente, tempo, chamadas, falhas, últimas chamadas e sinais (loop, erros, churn, parado, lento, fora do caminho). Use no ciclo do líder e ao receber um aviso [belt-panel].',
        inputSchema: { type: 'object', properties: {}, additionalProperties: false },
        isDeferred: false,
      })
    }
    if (isBeltRepo) {
      void refresh($)
      $.clock.every(180_000, () => void refresh($))
      $.clock.every(30_000, () => void tick($))
      void $.ui.open({ id: PANE, title: 'Belt' })
    }
    return next(e)
  })

  // O modelo de cada subagente só aparece no despacho; guarda para o painel e para a supervisão.
  on('agent.spawn', async ($, e, next) => {
    const spawned = await next(e)
    if (spawned.agentId && spawned.model) {
      const { agentId, model } = spawned
      await update($, models, all => ({ ...all, [agentId]: shortModel(model) }))
    }
    return spawned
  }).catch(($, e, next) => next(e))

  on('command.run', { command: 'belt-panel' }, async $ => {
    if (!isBeltRepo) return { text: `Esta pasta não tem a esteira (${BELT} não existe).` }
    await $.ui.open({ id: PANE, title: 'Belt' })
    void refresh($)
    return { text: 'Painel Belt aberto.' }
  })

  on('tool.call', async ($, e, next) => {
    const { tool, tool_use_id: _id, agentId, requestMeta: _meta, ...input } = e as unknown as {
      tool: string; tool_use_id?: string; agentId?: string; requestMeta?: unknown; [k: string]: unknown
    }
    if (tool === TOOL_FULL) {
      const entries = await report($, false)
      const head = `Limites: loop ${LIMITS.loopRepeats} falhas iguais em ${LIMITS.window} chamadas; erros ${LIMITS.errorStreak} seguidos; churn ${LIMITS.churnEdits} edições/arquivo; parado ${LIMITS.stallMs / 60_000} min; lento 45 min (revisor 30).`
      const body = entries.length === 0 ? ['Nenhum subagente ativo.'] : entries.map(({ row, stats: s, signals: list, minutes }) => [
        `- ${row.name || row.id} id=${row.id} [${row.type}${row.model ? ` · ${row.model}` : ''}] ${row.status} — "${row.description}" — ${minutes} min, ${s?.calls ?? 0} chamadas, ${s?.fails ?? 0} falhas`,
        `  sinais: ${list.length ? list.map(x => `${SIGNAL_LABEL[x.kind]} ${x.detail}`).join(' | ') : 'nenhum'}`,
        `  últimas: ${(s?.recent ?? []).slice(-6).map(c => `${c.failed ? '✗' : '✓'} ${c.label}`).join(' · ') || '—'}`,
      ].join('\n'))
      return { result: [head, ...body].join('\n') }
    }

    const ran = await next(e)
    try {
      const command = typeof input.command === 'string' ? input.command : ''
      if (isBeltRepo && tool === 'Bash' && command.includes('belt.rb') && !/\bdigest\b|\bshow\b|\bboard\b/.test(command)) refreshSoon($)
      if (agentId) {
        let row = (await read($, agents)).find(a => a.id === agentId)
        if (!row) row = (await listAgents($)).find(a => a.id === agentId)
        const now = await $.clock.now()
        const failed = failedResult(ran as { isError?: true; text?: string; deny?: string })
        const failure = (ran as { text?: string; deny?: string }).deny ?? (ran as { text?: string }).text ?? ''
        await update($, workers, all => ({
          ...all,
          [agentId]: record(all[agentId] ?? emptyStats(now), row?.type ?? '', { tool, input }, failed, now, failure),
        }))
        if (isBeltWorker(row)) await evaluate($)
      }
    } catch {
      // Sensor nunca atrapalha a chamada.
    }
    return ran
  }).catch(($, e, next) => next(e)) // sensor: falhou, a chamada segue como se ele não existisse

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (!isBeltRepo || e.props.hasSurvey) return next(e)
    const els = drawable($.ui.resolve(e), e.surface)
    const data = await viewModel($, e.props.bodyColumns, true)
    return Band({ els, model: data, actions: actionsFor($) })
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const els = drawable($.ui.resolve(e), e.surface)
    const data = await viewModel($, Math.max(24, e.props.bodyColumns), false)
    return Panel({ els, model: data, actions: actionsFor($) })
  })
}
