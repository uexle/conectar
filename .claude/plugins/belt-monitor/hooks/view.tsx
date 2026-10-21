// Desenho do painel (P1, lista de execução) e da faixa (B1, pontos de status).
// Puro: recebe os elementos do surface, os dados e as ações. Segue o design system do Claude:
// contenção, linhas em vez de cartões, dois pesos, argila só para o que o Claude está fazendo.
import type { ElementTable, RenderChildren } from 'claude-code'

import type { AgentRow, Board, BoardItem, Signal, WorkerStats } from '../types'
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

export const QUEUE_CHIPS = 6

const CLAY = '#D97757'
const AMBER = '#EF9F27'
const RED = '#E24B4A'

const ago = (iso: string, now: number) => {
  const at = Date.parse(iso)
  if (Number.isNaN(at)) return ''
  const min = Math.max(0, Math.round((now - at) / 60_000))
  return min < 1 ? 'agora' : min < 60 ? `há ${min} min` : `há ${Math.round(min / 60)} h`
}

const queuedCount = (board: Board | null) => (board ? Object.values(board.queue).reduce((n, items) => n + items.length, 0) : 0)

// O título da seção é texto pequeno e esmaecido; só o glifo à direita é botão, porque o desktop
// desenha todo Button como botão nativo (mesmo plain), e um título inteiro em botão grita.
function header({ els, id, title, count, model, actions }: { els: Els; id: string; title: string; count: number; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  return (
    <Box flexDirection="row" justifyContent="space-between" alignItems="center">
      <Text size="caption" weight="medium" dimColor>{title}{count > 0 ? `  ${count}` : ''}</Text>
      <Button key={`sec-${id}`} plain dimColor label={model.collapsed[id] ? '▸' : '▾'} onPress={() => actions.toggle(id)} />
    </Box>
  )
}

// Linha fina entre seções, centrada numa faixa de 13 px que dá respiro acima e abaixo; o terminal separa só pelo espaço.
function divider(els: Els, key: string) {
  const { Svg } = els
  if (!Svg) return null
  const source = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 13" width="100%" height="13" preserveAspectRatio="none"><rect y="6" width="300" height="1" fill="#888780" fill-opacity="0.45"/></svg>'
  return <Svg key={key} source={source} alt="" height={13} />
}

function section(args: { els: Els; id: string; title: string; count: number; model: Model; actions: Actions; body: RenderChildren; first?: boolean }) {
  const { Box } = args.els
  return (
    <Box key={`box-${args.id}`} flexDirection="column" gap="sm">
      {!args.first && divider(args.els, `hr-${args.id}`)}
      {header(args)}
      {!args.model.collapsed[args.id] && (
        <Box flexDirection="column" gap="sm">
          {args.body}
        </Box>
      )}
    </Box>
  )
}

// Barra fina de tempo contra o orçamento: SVG no desktop, traços no terminal (Els.Svg só existe fora do terminal).
function bar(els: Els, key: string, ratio: number, tone: 'clay' | 'warn' | 'bad') {
  const { Box, Svg, Text } = els
  const r = Math.max(0, Math.min(1, ratio))
  const color = tone === 'bad' ? RED : tone === 'warn' ? AMBER : CLAY
  if (Svg) {
    const w = Math.max(2, Math.round(r * 300))
    const source = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 4" width="100%" height="4" preserveAspectRatio="none"><rect width="300" height="4" rx="2" fill="#888780" fill-opacity="0.22"/><rect width="${w}" height="4" rx="2" fill="${color}"/></svg>`
    return <Svg key={key} source={source} alt={`${Math.round(r * 100)}% do orçamento de tempo`} height={4} />
  }
  const filled = Math.round(r * 20)
  return (
    <Box key={key} flexDirection="row">
      {filled > 0 && <Text color={tone === 'bad' ? 'error' : tone === 'warn' ? 'warning' : 'claude'}>{'━'.repeat(filled)}</Text>}
      {filled < 20 && <Text dimColor>{'─'.repeat(20 - filled)}</Text>}
    </Box>
  )
}

function ownerRow(els: Els, item: BoardItem, actions: Actions) {
  const { Box, Button, Link, Text } = els
  if (item.kind === 'learn') {
    return (
      <Box key="o-learn" flexDirection="row" justifyContent="space-between" alignItems="center" columnGap={1}>
        <Text size="footnote" wrap="truncate-end">{item.count} aprendizados para o lote</Text>
        <Button key="learn" label="Rodar lote" onPress={() => actions.fill('roda o lote learn')} />
      </Box>
    )
  }
  const meta = item.kind === 'merge'
    ? (
      <Text size="caption" wrap="truncate-end">
        <Text color={item.checks === 'pass' ? 'success' : item.checks === 'fail' ? 'error' : 'warning'}>
          {item.checks === 'pass' ? 'CI verde' : item.checks === 'fail' ? 'CI vermelho' : `CI ${item.checks}`}
        </Text>
        <Text dimColor> · PR #{item.pr} · {item.would_auto === 'yes' ? 'risco baixo' : 'revisão sua'}{item.human_reasons?.length ? ` (${item.human_reasons.join(', ')})` : ''}</Text>
      </Text>
    )
    : item.kind === 'question'
      ? <Text size="caption" color="warning" wrap="truncate-end">{item.question}</Text>
      : <Text size="caption" color="error" wrap="truncate-end">{item.reason}</Text>
  return (
    <Box key={`o-${item.issue}`} flexDirection="row" justifyContent="space-between" alignItems="center" columnGap={1}>
      <Box flexDirection="column" flexGrow={1} flexShrink={1}>
        <Text size="footnote" wrap="truncate-end">
          <Link key={`l-${item.issue}`} href={item.url} label={`#${item.issue}`} /> {item.title}
        </Text>
        {meta}
      </Box>
      <Box flexDirection="row" columnGap={1} flexShrink={0}>
        {item.kind === 'merge' && (
          <>
            <Button key={`ok-${item.issue}`} variant="primary" label="Autorizar" onPress={() => actions.fill(`pode mergear #${item.issue}`)} />
            <Button key={`back-${item.issue}`} label="Devolver" onPress={() => actions.fill(`devolve #${item.issue}: `)} />
          </>
        )}
        {item.kind === 'question' && (
          <Button key={`ans-${item.issue}`} variant="primary" label="Responder" onPress={() => actions.fill(`#${item.issue}: `)} />
        )}
        {item.kind === 'attention' && (
          <Button key={`att-${item.issue}`} label="Pedir ao líder" onPress={() => actions.fill(`resolve #${item.issue}: `)} />
        )}
      </Box>
    </Box>
  )
}

function workerRow(els: Els, worker: WorkerView, actions: Actions) {
  const { Box, Button, Text } = els
  const { row, stats, signals: list, minutes } = worker
  const title = row.description || row.name || row.id
  const budget = (row.type === 'belt-reviewer' ? LIMITS.slowReviewMs : LIMITS.slowMs) / 60_000
  const ratio = minutes / budget
  const tone = list.length || ratio >= 1 ? 'bad' : ratio >= 0.8 ? 'warn' : 'clay'
  const role = ({ 'belt-builder': 'construtor', 'belt-reviewer': 'revisor', 'belt-specifier': 'especificador' } as Record<string, string>)[row.type] ?? row.type
  const isBelt = row.type.startsWith('belt-')
  const first = list[0]
  return (
    <Box key={`w-${row.id}`} flexDirection="column" gap="xs">
      <Box flexDirection="row" justifyContent="space-between" alignItems="center" columnGap={1}>
        <Box flexGrow={1} flexShrink={1}>
          <Text key={`title-${row.id}`} size="footnote" wrap="truncate-end">
            <Text color={first ? 'error' : row.status === 'running' ? 'claude' : undefined} dimColor={!first && row.status !== 'running'}>● </Text>
            {title}
            <Text dimColor> · {role}{row.model ? ` · ${row.model}` : ''}</Text>
          </Text>
        </Box>
        <Box flexDirection="row" alignItems="center" columnGap={1} flexShrink={0}>
          <Text size="caption" color={first ? 'error' : undefined} dimColor={!first}>
            {first ? SIGNAL_LABEL[first.kind].toLowerCase() : `${minutes}/${budget} min`}
          </Text>
          <Button key={`view-${row.id}`} plain dimColor label="↗" onPress={() => actions.view(row.id)} />
        </Box>
      </Box>
      {bar(els, `bar-${row.id}`, ratio, tone)}
      {first && (
        <>
          {list.map(signal => (
            <Text key={`s-${row.id}-${signal.kind}`} size="caption" color="error" wrap="truncate-end">{SIGNAL_LABEL[signal.kind]} · {signal.detail}</Text>
          ))}
          {isBelt && (
            <Box flexDirection="row" columnGap={1}>
              <Button key={`steer-${row.id}`} label="Direcionar" onPress={() => actions.fill(`direcione o trabalhador "${title}": `)} />
              <Button key={`swap-${row.id}`} label="Substituir" onPress={() => actions.fill(`substitua o trabalhador "${title}" (${list.map(s => SIGNAL_LABEL[s.kind]).join(', ')})`)} />
            </Box>
          )}
        </>
      )}
      {!first && stats && stats.fails > 0 && (
        <Text size="caption" dimColor>{stats.calls} chamadas · {stats.fails} falhas</Text>
      )}
    </Box>
  )
}

const QUEUE_ROWS = [
  ['review', 'Revisão'],
  ['revising', 'Correção'],
  ['ready', 'Pronta'],
  ['specifying', 'Spec'],
  ['inbox', 'Entrada'],
] as const

// Uma linha por etapa: nome e contagem, e até QUEUE_CHIPS números (em ordem de prioridade) + "+N".
function queueRow(els: Els, key: string, label: string, items: BoardItem[], note?: (item: BoardItem) => string) {
  const { Box, Link, Text } = els
  const shown = items.slice(0, QUEUE_CHIPS)
  const rest = items.length - shown.length
  return (
    <Box key={`q-${key}`} flexDirection="column" gap="xs">
      <Box flexDirection="row" justifyContent="space-between">
        <Text size="caption" weight="medium">{label}</Text>
        <Text size="caption" dimColor tabular>{items.length}</Text>
      </Box>
      <Box flexDirection="row" flexWrap="wrap" columnGap={2} rowGap="xs">
        {shown.map(item => (
          <Text key={`qi-${key}-${item.issue}`} size="footnote" dimColor>
            <Link key={`ql-${key}-${item.issue}`} href={item.url} label={`#${item.issue}`} />{note ? note(item) : ''}
          </Text>
        ))}
        {rest > 0 && <Text key={`qm-${key}`} size="footnote" dimColor>+{rest}</Text>}
      </Box>
    </Box>
  )
}

// Âncora de programa: uma linha com o progresso das fatias, nunca uma pergunta ao dono.
function programRow(els: Els, item: BoardItem) {
  const { Link, Text } = els
  return (
    <Text key={`p-${item.issue}`} size="caption" dimColor wrap="truncate-end">
      Programa <Link key={`pl-${item.issue}`} href={item.url} label={`#${item.issue}`} /> · {item.open} fatias abertas, {item.waiting} à espera
    </Text>
  )
}

function queue(els: Els, board: Board) {
  const { Box, Text } = els
  const rows = QUEUE_ROWS.filter(([key]) => (board.queue[key]?.length ?? 0) > 0)
  const programs = board.programs ?? []
  if (rows.length === 0 && board.waiting.length === 0 && board.unfinalized.length === 0 && programs.length === 0) {
    return <Text size="footnote" dimColor>Fila vazia.</Text>
  }
  return (
    <Box flexDirection="column" gap="md">
      {programs.map(item => programRow(els, item))}
      {rows.map(([key, label]) => queueRow(els, key, label, board.queue[key] ?? []))}
      {board.waiting.length > 0 && queueRow(els, 'waiting', 'Espera dependência', board.waiting, item => ` ← ${(item.blocked_by ?? []).map(n => `#${n}`).join(',')}`)}
      {board.unfinalized.length > 0 && queueRow(els, 'unfinalized', 'Por finalizar', board.unfinalized)}
    </Box>
  )
}

export function Panel({ els, model, actions }: { els: Els; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const { board } = model
  const owner = board?.owner ?? []
  const others = board?.running.filter(item => !model.workers.some(w => w.row.description.includes(`#${item.issue}`))) ?? []
  const base = { els, model, actions }
  return (
    <Box flexDirection="column" gap="sm" paddingX={1}>
      <Box flexDirection="row" justifyContent="space-between" alignItems="center">
        <Text size="caption" dimColor>{board ? `Atualizado ${ago(board.at, model.now)}` : 'Lendo a fila no GitHub…'}</Text>
        <Button key="refresh" plain dimColor label="↻" onPress={() => actions.refresh()} />
      </Box>
      {model.error !== '' && <Text color="error" size="caption" wrap="truncate-end">Não deu para ler a fila: {model.error}</Text>}
      {section({ ...base, id: 'owner', title: 'Para você', count: owner.length, first: true, body: (
        owner.length === 0 ? <Text size="footnote" dimColor>Nada esperando por você.</Text> : <>{owner.map(item => ownerRow(els, item, actions))}</>
      ) })}
      {section({ ...base, id: 'workers', title: 'Em andamento', count: model.workers.length + others.length, body: (
        <>
          {model.workers.length === 0 && others.length === 0 && <Text size="footnote" dimColor>Ninguém rodando agora.</Text>}
          {model.workers.map(worker => workerRow(els, worker, actions))}
          {others.map(item => (
            <Text key={`c-${item.issue}`} size="caption" dimColor wrap="truncate-end">○ #{item.issue} {item.stage} em outra sessão · {item.age}</Text>
          ))}
        </>
      ) })}
      {section({ ...base, id: 'queue', title: 'Fila', count: queuedCount(board), body: board ? queue(els, board) : <Text dimColor>…</Text> })}
    </Box>
  )
}

// B1: uma linha só, um texto com spans coloridos, cortado com reticências se faltar largura.
export function Band({ els, model, actions }: { els: Els; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const owner = model.board?.owner.length ?? 0
  const running = model.workers.filter(w => w.row.status === 'running').length
  const flagged = model.workers.filter(w => w.signals.length > 0).length
  const queued = queuedCount(model.board)
  const idle = owner + running + flagged + queued === 0 && model.error === ''
  return (
    <Box flexDirection="row" alignItems="center" columnGap={2} flexWrap="nowrap" paddingLeft="sm">
      <Box flexGrow={1} flexShrink={1} overflow="hidden">
        <Text wrap="truncate-end">
          <Text weight="medium">Esteira</Text>
          {idle && <Text dimColor>   tudo em dia</Text>}
          {owner > 0 && <Text color="warning">   ● {owner} {owner === 1 ? 'sua' : 'suas'}</Text>}
          {running > 0 && <Text color="claude">   ● {running} rodando</Text>}
          {flagged > 0 && <Text color="error">   ● {flagged} {flagged === 1 ? 'alerta' : 'alertas'}</Text>}
          {queued > 0 && <Text dimColor>   {queued} na fila</Text>}
          {model.error !== '' && <Text color="error">   fila ilegível</Text>}
        </Text>
      </Box>
      <Button key="open" label="Abrir painel" onPress={() => actions.openPane()} />
    </Box>
  )
}
