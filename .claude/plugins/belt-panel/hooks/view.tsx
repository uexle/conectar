// Desenho do painel e da barra. Puro: recebe os elementos do surface, os dados e as ações.
// Texto nativo (quebra de linha sozinho, fonte e tema do app), uma cor por etapa e traços finos em SVG
// no desktop; o terminal desenha o mesmo com caracteres. Sem caixas nem bordas: hierarquia por tipo e espaço.
import type { ElementTable, RenderChildren } from 'claude-code'

import type { AgentRow, Board, BoardItem, Signal, WorkerStats } from '../types'
import { hairline, progressBar, segmentBar, segmentCells } from './bars'
import type { Piece } from './bars'
import { DANGER, FLOW, IDLE, OK, STAGE, WARN } from './palette'
import type { StageKey } from './palette'
import { LIMITS, SIGNAL_LABEL } from './watch'

export type Els = Pick<ElementTable<'desktop'>, 'Box' | 'Text' | 'Button' | 'Link'> & { Svg?: ElementTable<'desktop'>['Svg'] }

export type WorkerView = { row: AgentRow; stats?: WorkerStats; signals: Signal[]; minutes: number }

export type Model = {
  board: Board | null
  error: string
  workers: WorkerView[]
  now: number
  width: number
  collapsed: Record<string, boolean>
}

export type Actions = {
  fill: (text: string) => void
  view: (agentId: string) => void
  refresh: () => void
  toggle: (section: string) => void
  openPane: () => void
}

// Issues listadas por etapa da fila; o resto vira "+N mais".
const QUEUE_SHOWN = 6

// Abaixo disto (em colunas) o resumo da barra deixa só pontos e números.
const COMPACT_COLUMNS = 64

// Largura útil em px: 8 por coluna, menos 8 que o app reserva, menos o respiro que o próprio desenho põe nas laterais.
const lineWidth = (columns: number, pad: number) => Math.max(80, columns * 8 - 8 - pad)

// O painel põe 1 coluna de respiro de cada lado; a barra deixa o do app e não soma o seu.
const PANEL_PAD = 16

const ago = (iso: string, now: number) => {
  const at = Date.parse(iso)
  if (Number.isNaN(at)) return ''
  const min = Math.max(0, Math.round((now - at) / 60_000))
  return min < 1 ? 'agora' : min < 60 ? `há ${min} min` : `há ${Math.round(min / 60)} h`
}

// Tudo o que a seção Fila lista: as etapas, as que esperam dependência e as por finalizar.
const queuedCount = (board: Board | null) =>
  board ? Object.values(board.queue).reduce((n, items) => n + items.length, 0) + board.waiting.length + board.unfinalized.length : 0

const ROLE = { 'belt-builder': 'construtor', 'belt-reviewer': 'revisor', 'belt-specifier': 'especificador' } as Record<string, string>

const budgetMinutes = (row: AgentRow) => (row.type === 'belt-reviewer' ? LIMITS.slowReviewMs : LIMITS.slowMs) / 60_000

// Os que rodam em outra sessão: só o digest sabe deles.
const otherRunning = (model: Model) => model.board?.running.filter(item => !model.workers.some(w => w.row.description.includes(`#${item.issue}`))) ?? []

// O que espera pelo dono, sem o lote de aprendizado (que tem seção própria).
const ownerItems = (model: Model) => (model.board?.owner ?? []).filter(item => item.kind !== 'learn')

// ---------------------------------------------------------------------------
// Números do momento: o painel e a barra leem os mesmos.

type Counts = { owner: number; learn: number; running: number; alerts: number; queued: number }

function counts(model: Model): Counts {
  return {
    owner: ownerItems(model).length,
    learn: model.board?.learn_pending ?? 0,
    running: model.workers.filter(w => w.row.status === 'running').length + otherRunning(model).length,
    alerts: model.workers.filter(w => w.signals.length > 0).length,
    queued: queuedCount(model.board),
  }
}

// Peças do fluxo, na ordem em que a issue anda: o traço da fila e o da barra usam as mesmas cores.
function pieces(model: Model): Piece[] {
  const board = model.board
  if (!board) return []
  const q = (key: string) => board.queue[key]?.length ?? 0
  const n: Record<StageKey, number> = {
    inbox: q('inbox'),
    waiting: board.waiting.length,
    specifying: q('specifying'),
    ready: q('ready'),
    running: model.workers.length + otherRunning(model).length,
    revising: q('revising'),
    review: q('review'),
    owner: ownerItems(model).length,
    unfinalized: board.unfinalized.length,
  }
  return FLOW.map(key => ({ n: n[key], color: STAGE[key].color }))
}

// A cor do LED do cabeçalho: o pior estado primeiro.
const stateColor = (c: Counts, error: string) =>
  error !== '' || c.alerts > 0 ? DANGER : c.owner > 0 ? STAGE.owner.color : c.running > 0 ? STAGE.running.color : OK

// ---------------------------------------------------------------------------
// Traços: SVG no desktop, caracteres no terminal.

function fio(els: Els, key: string, model: Model, columns: number, pad: number) {
  const { Box, Svg, Text } = els
  const list = pieces(model)
  if (Svg) {
    const alt = `Fila por etapa: ${FLOW.map((k, i) => ((list[i]?.n ?? 0) > 0 ? `${STAGE[k].label} ${list[i]?.n}` : '')).filter(Boolean).join(', ') || 'vazia'}`
    const w = lineWidth(columns, pad)
    return <Svg key={key} source={segmentBar(list, w)} alt={alt} width={w} height={3} />
  }
  const cells = segmentCells(list, Math.max(10, columns - 2))
  return (
    <Box key={key} flexDirection="row">
      {cells.length === 0 ? <Text dimColor>{'─'.repeat(Math.max(10, columns - 2))}</Text> : cells.map((cell, i) => <Text key={`${key}-${i}`} color={cell.color}>{'━'.repeat(cell.width)}</Text>)}
    </Box>
  )
}

function meter(els: Els, key: string, ratio: number, color: string, columns: number) {
  const w = lineWidth(columns, PANEL_PAD)
  const { Box, Svg, Text } = els
  if (Svg) return <Svg key={key} source={progressBar(ratio, color, w)} alt={`${Math.round(Math.min(1, ratio) * 100)}% do orçamento de tempo`} width={w} height={3} />
  const filled = Math.round(Math.max(0, Math.min(1, ratio)) * 20)
  return (
    <Box key={key} flexDirection="row">
      {filled > 0 && <Text color={color}>{'━'.repeat(filled)}</Text>}
      {filled < 20 && <Text dimColor>{'─'.repeat(20 - filled)}</Text>}
    </Box>
  )
}

// ---------------------------------------------------------------------------
// Estrutura: cabeçalho, seções com rótulo em caixa alta e o mesmo ritmo de item.

// Os contadores que têm algo, na ordem em que o dono os lê; o painel e a barra os juntam com " · ".
function counters(els: Els, c: Counts) {
  const { Text } = els
  const part = (key: string, n: number, color: string | undefined, word: string) => (
    <Text key={key}>
      <Text weight="semibold" color={color}>{n}</Text>
      <Text dimColor> {word}</Text>
    </Text>
  )
  return [
    c.owner > 0 ? part('o', c.owner, STAGE.owner.color, 'para você') : null,
    c.running > 0 ? part('r', c.running, STAGE.running.color, 'rodando') : null,
    c.alerts > 0 ? part('a', c.alerts, DANGER, c.alerts === 1 ? 'alerta' : 'alertas') : null,
    c.queued > 0 ? part('q', c.queued, undefined, 'na fila') : null,
  ].filter(item => item !== null)
}

// Separador só entre itens: nunca sobra um " · " no fim.
function joined(els: Els, items: RenderChildren[]) {
  const { Text } = els
  return items.map((item, i) => <Text key={`j-${i}`}>{i > 0 && <Text dimColor> · </Text>}{item}</Text>)
}

function summary(els: Els, c: Counts) {
  const { Text } = els
  const items = counters(els, c)
  if (items.length === 0) return <Text size="footnote" dimColor>tudo em dia</Text>
  return <Text size="footnote">{joined(els, items)}</Text>
}

// O rótulo é texto pequeno e esmaecido; só o glifo à direita é botão, porque o desktop desenha todo
// Button como botão nativo, e um título inteiro em botão grita.
function section({ els, model, actions, id, title, count, body }: { els: Els; model: Model; actions: Actions; id: string; title: string; count?: number; body: RenderChildren }) {
  const { Box, Button, Text } = els
  const isOpen = !model.collapsed[id]
  return (
    <Box key={`box-${id}`} flexDirection="column" gap="sm">
      <Box flexDirection="row" justifyContent="space-between" alignItems="center">
        <Text size="caption" weight="semibold" dimColor>{title.toUpperCase()}{count ? `  ·  ${count}` : ''}</Text>
        <Button key={`sec-${id}`} plain dimColor label={isOpen ? '▾' : '▸'} onPress={() => actions.toggle(id)} />
      </Box>
      {isOpen && (
        <Box flexDirection="column" gap="md">
          {body}
        </Box>
      )}
    </Box>
  )
}

// Fio entre dois itens da mesma seção: SVG de 1 px no desktop, traços esmaecidos no terminal.
function divider(els: Els, key: string, columns: number) {
  const { Svg, Text } = els
  if (Svg) {
    const w = lineWidth(columns, PANEL_PAD)
    return <Svg key={key} source={hairline(w)} alt="" width={w} height={1} />
  }
  return <Text key={key} dimColor>{'─'.repeat(Math.max(8, Math.min(60, columns - 4)))}</Text>
}

// Intercala um fio entre os itens (nunca antes do primeiro nem depois do último).
function separated(els: Els, id: string, items: RenderChildren[], columns: number) {
  return items.flatMap((item, i) => (i === 0 ? [item] : [divider(els, `hr-${id}-${i}`, columns), item]))
}

// Linha de ações de um item: a principal em tom cheio, as demais esmaecidas.
function actionRow(els: Els, key: string, buttons: { label: string; onPress: () => void; main?: boolean }[]) {
  const { Box, Button } = els
  return (
    <Box key={`act-${key}`} flexDirection="row" flexWrap="wrap" columnGap={1} rowGap="xs" marginTop="sm">
      {buttons.map(b => (
        <Button key={`${key}-${b.label}`} plain dimColor={!b.main} label={b.label} onPress={b.onPress} />
      ))}
    </Box>
  )
}

// ---------------------------------------------------------------------------
// Seções.

function learnItem(els: Els, n: number, actions: Actions) {
  const { Box, Text } = els
  return (
    <Box key="learn" flexDirection="column" gap="xs">
      <Text size="footnote" weight="medium"><Text color={IDLE}>● </Text>Lote de aprendizados</Text>
      <Text size="caption" dimColor>{n} {n === 1 ? 'issue com aprendizado pendente' : 'issues com aprendizado pendente'}</Text>
      {actionRow(els, 'learn', [{ label: 'Rodar lote', main: true, onPress: () => actions.fill('roda o lote learn') }])}
    </Box>
  )
}

function ownerItem(els: Els, item: BoardItem, actions: Actions) {
  const { Box, Link, Text } = els
  const color = item.kind === 'attention' ? DANGER : STAGE.owner.color
  const ci = item.checks === 'pass' ? OK : item.checks === 'fail' ? DANGER : WARN
  const meta = item.kind === 'merge'
    ? (
      <Text size="caption">
        <Text color={ci}>{item.checks === 'pass' ? 'CI verde' : item.checks === 'fail' ? 'CI vermelho' : `CI ${item.checks}`}</Text>
        <Text dimColor> · PR #{item.pr} · </Text>
        <Text color={item.would_auto === 'yes' ? OK : WARN}>{item.would_auto === 'yes' ? 'risco baixo' : 'revisão sua'}</Text>
        {item.human_reasons?.length ? <Text dimColor> · {item.human_reasons.join(', ')}</Text> : null}
      </Text>
    )
    : item.kind === 'question'
      ? <Text size="caption" dimColor>{item.question}</Text>
      : <Text size="caption" color={DANGER}>{item.reason}</Text>
  const n = item.issue
  const buttons = item.kind === 'merge'
    ? [
      { label: 'Autorizar', main: true, onPress: () => actions.fill(`pode mergear #${n}`) },
      { label: 'Devolver', onPress: () => actions.fill(`devolve #${n}: `) },
    ]
    : item.kind === 'question'
      ? [{ label: 'Responder', main: true, onPress: () => actions.fill(`#${n}: `) }]
      : [{ label: 'Pedir ao líder', main: true, onPress: () => actions.fill(`resolve #${n}: `) }]
  return (
    <Box key={`o-${n}`} flexDirection="column" gap="xs">
      <Text size="footnote" weight="medium">
        <Text color={color}>● </Text>
        <Link key={`l-${n}`} href={item.url} label={`#${n}`} /> {item.title}
      </Text>
      {meta}
      {actionRow(els, `o-${n}`, buttons)}
    </Box>
  )
}

function workerTone(worker: WorkerView) {
  const ratio = worker.minutes / budgetMinutes(worker.row)
  if (worker.signals.length || ratio >= 1) return DANGER
  if (ratio >= 0.8) return WARN
  return worker.row.status === 'running' ? STAGE.running.color : IDLE
}

function workerItem(els: Els, worker: WorkerView, actions: Actions, columns: number) {
  const { Box, Text } = els
  const { row, stats, signals: list, minutes } = worker
  const title = row.description || row.name || row.id
  const budget = budgetMinutes(row)
  const color = workerTone(worker)
  const isBelt = row.type.startsWith('belt-')
  const meta = [ROLE[row.type] ?? row.type, row.model, stats ? `${stats.calls} chamadas` : ''].filter(Boolean).join(' · ')
  const buttons = [
    ...(isBelt && list.length > 0
      ? [
        { label: 'Direcionar', main: true, onPress: () => actions.fill(`direcione o trabalhador "${title}": `) },
        { label: 'Substituir', onPress: () => actions.fill(`substitua o trabalhador "${title}" (${list.map(s => SIGNAL_LABEL[s.kind]).join(', ')})`) },
      ]
      : []),
    { label: 'Ver conversa ↗', onPress: () => actions.view(row.id) },
  ]
  return (
    <Box key={`w-${row.id}`} flexDirection="column" gap="xs">
      <Box flexDirection="row" justifyContent="space-between" alignItems="flex-start" columnGap={1}>
        <Box flexGrow={1} flexShrink={1}>
          <Text size="footnote" weight="medium"><Text color={color}>● </Text>{title}</Text>
        </Box>
        <Box flexShrink={0}>
          <Text size="caption" color={color === DANGER ? DANGER : undefined} dimColor={color !== DANGER} tabular>{minutes}/{budget} min</Text>
        </Box>
      </Box>
      {meter(els, `m-${row.id}`, minutes / budget, color, columns)}
      <Text size="caption" dimColor>
        {meta}
        {stats && stats.fails > 0 ? <Text color={DANGER}> · {stats.fails} falhas</Text> : null}
      </Text>
      {list.map(signal => (
        <Text key={`s-${row.id}-${signal.kind}`} size="caption" color={DANGER}>{SIGNAL_LABEL[signal.kind]} · {signal.detail}</Text>
      ))}
      {actionRow(els, `w-${row.id}`, buttons)}
    </Box>
  )
}

// Etapas da fila em ordem de prioridade (a primeira é a que o dono olha antes).
const QUEUE_ROWS = ['review', 'revising', 'ready', 'specifying', 'inbox'] as const

// Uma etapa: ponto na cor dela, nome e contagem; embaixo uma issue por linha (número e título alinhados),
// até QUEUE_SHOWN, e "+N mais" para o resto.
function queueRow(els: Els, stage: StageKey, items: BoardItem[], note?: (item: BoardItem) => string) {
  const key = stage
  const { Box, Link, Text } = els
  const shown = items.slice(0, QUEUE_SHOWN)
  const rest = items.length - shown.length
  return (
    <Box key={`q-${key}`} flexDirection="column" gap="xs">
      <Box flexDirection="row" justifyContent="space-between">
        <Text size="caption" weight="medium"><Text color={STAGE[stage].color}>● </Text>{STAGE[stage].label}</Text>
        <Text size="caption" dimColor tabular>{items.length}</Text>
      </Box>
      <Box flexDirection="column" gap="xs">
        {shown.map(item => (
          <Box key={`qi-${key}-${item.issue}`} flexDirection="row" alignItems="flex-start" columnGap={1}>
            <Box minWidth={5} flexShrink={0}>
              <Text size="footnote" dimColor><Link key={`ql-${key}-${item.issue}`} href={item.url} label={`#${item.issue}`} /></Text>
            </Box>
            <Box flexGrow={1} flexShrink={1}>
              <Box flexDirection="column">
                <Text size="footnote">{item.title}</Text>
                {note ? <Text size="caption" dimColor>{note(item)}</Text> : null}
              </Box>
            </Box>
          </Box>
        ))}
        {rest > 0 && <Text key={`qm-${key}`} size="caption" dimColor>+{rest} mais</Text>}
      </Box>
    </Box>
  )
}

// Âncora de programa: uma linha com o progresso das fatias, nunca uma pergunta ao dono.
function programRow(els: Els, item: BoardItem) {
  const { Link, Text } = els
  return (
    <Text key={`p-${item.issue}`} size="caption" dimColor>
      Programa <Link key={`pl-${item.issue}`} href={item.url} label={`#${item.issue}`} /> · {item.open} fatias abertas, {item.waiting} à espera
    </Text>
  )
}

function queue(els: Els, model: Model, columns: number) {
  const { Box, Text } = els
  const board = model.board
  if (!board) return <Text dimColor>…</Text>
  const rows = QUEUE_ROWS.filter(key => (board.queue[key]?.length ?? 0) > 0)
  const programs = board.programs ?? []
  if (rows.length === 0 && board.waiting.length === 0 && board.unfinalized.length === 0 && programs.length === 0) {
    return <Text size="footnote" dimColor>Fila vazia.</Text>
  }
  return (
    <Box flexDirection="column" gap="md">
      {fio(els, 'fio', model, columns, PANEL_PAD)}
      {programs.map(item => programRow(els, item))}
      {rows.map(key => queueRow(els, key, board.queue[key] ?? []))}
      {board.waiting.length > 0 && queueRow(els, 'waiting', board.waiting, item => `espera ${(item.blocked_by ?? []).map(n => `#${n}`).join(', ')}`)}
      {board.unfinalized.length > 0 && queueRow(els, 'unfinalized', board.unfinalized)}
    </Box>
  )
}

export function Panel({ els, model, actions }: { els: Els; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const { board } = model
  const c = counts(model)
  const others = otherRunning(model)
  const owner = ownerItems(model)
  const base = { els, model, actions }
  return (
    <Box flexDirection="column" gap="lg" paddingX={1}>
      <Box flexDirection="column" gap="xs">
        <Box flexDirection="row" justifyContent="space-between" alignItems="center" columnGap={1}>
          <Box flexDirection="row" alignItems="center" columnGap={1}>
            <Text size="heading" weight="semibold">Belt</Text>
            <Text size="caption" color={stateColor(c, model.error)}>●</Text>
          </Box>
          <Box flexDirection="row" alignItems="center" columnGap={1} flexShrink={0}>
            <Text size="caption" dimColor>{board ? `atualizado ${ago(board.at, model.now)}` : 'lendo a fila…'}</Text>
            <Button key="refresh" plain dimColor label="↻" onPress={() => actions.refresh()} />
          </Box>
        </Box>
        {summary(els, c)}
        {model.error !== '' && <Text color={DANGER} size="caption">Não deu para ler a fila: {model.error}</Text>}
      </Box>
      {c.learn > 0 && section({ ...base, id: 'learn', title: 'Aprendizado', count: c.learn, body: learnItem(els, c.learn, actions) })}
      {section({ ...base, id: 'owner', title: 'Para você', count: owner.length, body: (
        owner.length === 0 ? <Text size="footnote" dimColor>Nada esperando por você.</Text> : <>{separated(els, 'owner', owner.map(item => ownerItem(els, item, actions)), model.width)}</>
      ) })}
      {section({ ...base, id: 'workers', title: 'Em andamento', count: model.workers.length + others.length, body: (
        <>
          {model.workers.length === 0 && others.length === 0 && <Text size="footnote" dimColor>Ninguém rodando agora.</Text>}
          {separated(els, 'workers', model.workers.map(worker => workerItem(els, worker, actions, model.width)), model.width)}
          {others.map(item => (
            <Text key={`c-${item.issue}`} size="caption" dimColor>○ #{item.issue} {item.stage} em outra sessão · {item.age}</Text>
          ))}
        </>
      ) })}
      {section({ ...base, id: 'queue', title: 'Fila', count: c.queued, body: queue(els, model, model.width) })}
    </Box>
  )
}

// Barra acima do prompt (B2): o fluxo num traço fino e uma linha de resumo. Abaixo de COMPACT_COLUMNS
// o resumo vira pontos e números; a linha nunca passa de uma, e o que sobra é cortado com reticências.
export function Band({ els, model, actions }: { els: Els; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const c = counts(model)
  const isCompact = model.width < COMPACT_COLUMNS
  const dotted = (key: string, n: number, color: string) => (
    <Text key={key} color={color}>● <Text weight="semibold">{n}</Text>  </Text>
  )
  const items = [...counters(els, c), ...(model.error !== '' ? [<Text key="e" color={DANGER}>fila ilegível</Text>] : [])]
  const wide = <Text wrap="truncate-end">{items.length === 0 ? <Text dimColor>tudo em dia</Text> : joined(els, items)}</Text>
  const compact = (
    <Text wrap="truncate-end">
      {items.length === 0 && <Text dimColor>em dia</Text>}
      {c.owner > 0 && dotted('o', c.owner, STAGE.owner.color)}
      {c.running > 0 && dotted('r', c.running, STAGE.running.color)}
      {c.alerts > 0 && dotted('a', c.alerts, DANGER)}
      {c.queued > 0 && <Text dimColor>{c.queued}</Text>}
      {model.error !== '' && <Text color={DANGER}>fila ilegível</Text>}
    </Text>
  )
  return (
    <Box flexDirection="column" gap="sm">
      {fio(els, 'band-fio', model, model.width, 0)}
      <Box flexDirection="row" alignItems="center" columnGap={2} flexWrap="nowrap">
        <Text weight="semibold">Belt</Text>
        <Box flexGrow={1} flexShrink={1} overflow="hidden">{isCompact ? compact : wide}</Box>
        <Box flexShrink={0}>
          <Button key="open" plain dimColor label="Abrir painel ›" onPress={() => actions.openPane()} />
        </Box>
      </Box>
    </Box>
  )
}
