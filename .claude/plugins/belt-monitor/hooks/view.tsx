// Desenho do painel e da faixa. Puro: recebe os elementos do surface, os dados e as ações.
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

const cut = (s: string, n: number) => (s.length > n ? `${s.slice(0, Math.max(1, n - 1))}…` : s)

const ago = (iso: string, now: number) => {
  const at = Date.parse(iso)
  if (Number.isNaN(at)) return ''
  const min = Math.max(0, Math.round((now - at) / 60_000))
  return min < 1 ? 'agora' : min < 60 ? `há ${min} min` : `há ${Math.round(min / 60)} h`
}

const STAGES = [
  { key: 'entrada', label: 'Entrada', color: '#94a3b8' },
  { key: 'spec', label: 'Spec', color: '#a78bfa' },
  { key: 'pronta', label: 'Pronta', color: '#38bdf8' },
  { key: 'construcao', label: 'Construção', color: '#34d399' },
  { key: 'revisao', label: 'Revisão', color: '#818cf8' },
  { key: 'voce', label: 'Você', color: '#f59e0b' },
] as const

type StageKey = (typeof STAGES)[number]['key']

export function stageCounts(board: Board | null): Record<StageKey, number> {
  const q = board?.queue ?? {}
  const running = (stage: string) => board?.running.filter(item => item.stage === stage).length ?? 0
  return {
    entrada: (q.inbox?.length ?? 0),
    spec: (q.specifying?.length ?? 0) + running('specifying'),
    pronta: q.ready?.length ?? 0,
    construcao: (q.revising?.length ?? 0) + running('developing') + running('revising'),
    revisao: (q.review?.length ?? 0) + running('review'),
    voce: board?.owner.filter(item => item.kind === 'merge' || item.kind === 'attention').length ?? 0,
  }
}

function pipelineSvg(counts: Record<StageKey, number>): string {
  const w = 104
  const nodes = STAGES.map((stage, i) => {
    const x = 6 + i * w
    const n = counts[stage.key]
    const opacity = n > 0 ? 1 : 0.45
    const arrow = i < STAGES.length - 1
      ? `<path d="M${x + 92} 36 l8 0 m-4 -4 l4 4 l-4 4" stroke="#94a3b8" stroke-width="1.5" fill="none" stroke-linecap="round" opacity="0.6"/>`
      : ''
    return `<g opacity="${opacity}">
      <rect x="${x}" y="8" width="88" height="56" rx="12" fill="${stage.color}" fill-opacity="${n > 0 ? 0.16 : 0.06}" stroke="${stage.color}" stroke-opacity="0.55"/>
      <text x="${x + 44}" y="29" text-anchor="middle" font-size="11" font-weight="500" fill="${stage.color}">${stage.label}</text>
      <text x="${x + 44}" y="53" text-anchor="middle" font-size="20" font-weight="650" fill="${stage.color}">${n}</text>
    </g>${arrow}`
  })
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 630 72" width="100%" font-family="system-ui, -apple-system, Segoe UI, sans-serif">${nodes.join('')}</svg>`
}

function Pipeline({ els, counts }: { els: Els; counts: Record<StageKey, number> }) {
  const { Svg, Text, Box } = els
  if (Svg) {
    const alt = STAGES.map(stage => `${stage.label} ${counts[stage.key]}`).join(', ')
    return <Svg source={pipelineSvg(counts)} alt={`Fluxo da esteira: ${alt}`} />
  }
  return (
    <Box flexDirection="row" flexWrap="wrap" columnGap={1}>
      {STAGES.map((stage, i) => (
        <Text key={stage.key} dimColor={counts[stage.key] === 0} color={stage.key === 'voce' && counts.voce > 0 ? 'warning' : undefined}>
          {stage.label} <Text bold>{counts[stage.key]}</Text>{i < STAGES.length - 1 ? ' ›' : ''}
        </Text>
      ))}
    </Box>
  )
}

function Stat({ els, value, label, color }: { els: Els; value: number; label: string; color?: 'warning' | 'error' | 'success' }) {
  const { Box, Text } = els
  return (
    <Box flexDirection="column" flexGrow={1} borderStyle="round" borderDimColor paddingX={1}>
      <Text size="heading" weight="semibold" color={value > 0 ? color : undefined} dimColor={value === 0}>{value}</Text>
      <Text size="caption" dimColor>{label}</Text>
    </Box>
  )
}

function Section({ els, id, title, count, model, actions, children }: {
  els: Els; id: string; title: string; count: number; model: Model; actions: Actions; children: RenderChildren
}) {
  const { Box, Button, Text } = els
  const isOpen = !model.collapsed[id]
  return (
    <Box flexDirection="column" gap="xs">
      <Button key={`sec-${id}`} plain onPress={() => actions.toggle(id)}>
        {isOpen ? '▾ ' : '▸ '}
        <Text bold>{title}</Text> <Text dimColor>{count}</Text>
      </Button>
      {isOpen && children}
    </Box>
  )
}

function OwnerCard({ els, item, model, actions }: { els: Els; item: BoardItem; model: Model; actions: Actions }) {
  const { Box, Button, Link, Text } = els
  const width = model.width - 4
  if (item.kind === 'learn') {
    return (
      <Box key="o-learn" flexDirection="column" borderStyle="round" borderDimColor paddingX={1}>
        <Text weight="medium">{item.count} aprendizados esperando o lote</Text>
        <Text size="caption" dimColor>Viram uma PR de docs/controles revisada como qualquer outra.</Text>
        <Box flexDirection="row" gap={1} marginTop="xs">
          <Button key="learn" label="Rodar lote learn" onPress={() => actions.fill('roda o lote learn')} />
        </Box>
      </Box>
    )
  }
  const tone = item.kind === 'question' ? 'warning' : item.kind === 'attention' ? 'error' : 'warning'
  return (
    <Box key={`o-${item.issue}`} flexDirection="column" borderStyle="round" borderColor={tone} paddingX={1}>
      <Box flexDirection="row" columnGap={1}>
        <Link key={`l-${item.issue}`} href={item.url} label={`#${item.issue}`} />
        <Text weight="medium">{cut(item.title, Math.max(12, width - 8))}</Text>
      </Box>
      {item.kind === 'merge' && (
        <Text size="caption">
          <Text dimColor>PR #{item.pr} · </Text>
          <Text color={item.checks === 'pass' ? 'success' : item.checks === 'fail' ? 'error' : 'warning'}>
            CI {item.checks === 'pass' ? 'verde' : item.checks === 'fail' ? 'vermelho' : item.checks}
          </Text>
          <Text dimColor> · {item.would_auto === 'yes' ? 'risco baixo' : 'revisão sua'}{item.human_reasons?.length ? ` (${item.human_reasons.join(', ')})` : ''}{item.lane ? ` · ${item.lane}` : ''}</Text>
        </Text>
      )}
      {item.kind === 'question' && <Text color="warning">{cut(item.question ?? '', width * 3)}</Text>}
      {item.kind === 'attention' && <Text color="error" size="caption">{item.reason}</Text>}
      <Box flexDirection="row" gap={1} marginTop="xs">
        {item.kind === 'merge' && (
          <>
            <Button key={`ok-${item.issue}`} variant="primary" label="Autorizar merge" onPress={() => actions.fill(`pode mergear #${item.issue}`)} />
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

function budgetBar(minutes: number, type: string) {
  const budget = (type === 'belt-reviewer' ? LIMITS.slowReviewMs : LIMITS.slowMs) / 60_000
  const ratio = Math.min(1, minutes / budget)
  const filled = Math.round(ratio * 10)
  const color = ratio >= 1 ? 'error' : ratio >= 0.7 ? 'warning' : 'success'
  return { bar: '▰'.repeat(filled) + '▱'.repeat(10 - filled), color, budget } as const
}

function WorkerCard({ els, worker, model, actions }: { els: Els; worker: WorkerView; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const { row, stats, signals: list, minutes } = worker
  const isBelt = row.type.startsWith('belt-')
  const title = row.description || row.name || row.id
  const { bar, color, budget } = budgetBar(minutes, row.type)
  const dot = list.length ? '⚠' : row.status === 'running' ? '●' : '○'
  const dotColor = list.length ? 'error' : row.status === 'running' ? 'success' : undefined
  const role = row.type === 'belt-builder' ? 'construtor' : row.type === 'belt-reviewer' ? 'revisor' : row.type
  return (
    <Box key={`w-${row.id}`} flexDirection="column" borderStyle="round" borderColor={list.length ? 'error' : undefined} borderDimColor={!list.length} paddingX={1}>
      <Box flexDirection="row" columnGap={1}>
        <Text color={dotColor}>{dot}</Text>
        <Text weight="medium">{cut(title, Math.max(10, model.width - 20))}</Text>
        <Text size="caption" dimColor>{role}</Text>
      </Box>
      <Text size="caption">
        <Text color={color}>{bar}</Text>
        <Text dimColor> {minutes}/{budget} min · {stats?.calls ?? 0} chamadas · {stats?.fails ?? 0} falhas</Text>
      </Text>
      {list.map(signal => (
        <Text key={`s-${row.id}-${signal.kind}`} size="caption" color={signal.kind === 'offpath' || signal.kind === 'loop' ? 'error' : 'warning'}>
          {SIGNAL_LABEL[signal.kind]} · {cut(signal.detail, model.width * 2)}
        </Text>
      ))}
      <Box flexDirection="row" gap={1} marginTop="xs">
        <Button key={`view-${row.id}`} label="Ver conversa" onPress={() => actions.view(row.id)} />
        {isBelt && list.length > 0 && (
          <>
            <Button key={`steer-${row.id}`} variant="primary" label="Direcionar" onPress={() => actions.fill(`direcione o trabalhador "${title}": `)} />
            <Button key={`swap-${row.id}`} label="Substituir" onPress={() => actions.fill(`substitua o trabalhador "${title}" (${list.map(s => SIGNAL_LABEL[s.kind]).join(', ')})`)} />
          </>
        )}
      </Box>
    </Box>
  )
}

function Queue({ els, board }: { els: Els; board: Board }) {
  const { Box, Link, Text } = els
  const rows = [
    ['review', 'Revisão'],
    ['revising', 'Correção'],
    ['ready', 'Pronta'],
    ['specifying', 'Spec'],
    ['inbox', 'Entrada'],
  ] as const
  const used = rows.filter(([key]) => (board.queue[key]?.length ?? 0) > 0)
  if (used.length === 0 && board.waiting.length === 0 && board.unfinalized.length === 0) {
    return <Text dimColor>Fila vazia.</Text>
  }
  const chip = (item: BoardItem, prefix: string) => (
    <Box key={`${prefix}-${item.issue}`} flexDirection="row">
      <Link key={`ql-${prefix}-${item.issue}`} href={item.url} label={`#${item.issue}`} />
      {item.lane !== '' && <Text size="caption" dimColor> {item.lane}</Text>}
    </Box>
  )
  return (
    <Box flexDirection="column" gap="xs">
      {used.map(([key, label]) => (
        <Box key={`q-${key}`} flexDirection="row" flexWrap="wrap" columnGap={2}>
          <Text size="caption" dimColor>{label}</Text>
          {(board.queue[key] ?? []).map(item => chip(item, key))}
        </Box>
      ))}
      {board.waiting.length > 0 && (
        <Box flexDirection="row" flexWrap="wrap" columnGap={2}>
          <Text size="caption" dimColor>Espera</Text>
          {board.waiting.map(item => (
            <Text key={`wt-${item.issue}`} size="caption">#{item.issue} ← {(item.blocked_by ?? []).map(n => `#${n}`).join(', ')}</Text>
          ))}
        </Box>
      )}
      {board.unfinalized.length > 0 && (
        <Text size="caption" dimColor>Por finalizar: {board.unfinalized.map(item => `#${item.issue}`).join(' ')}</Text>
      )}
    </Box>
  )
}

export function Panel({ els, model, actions }: { els: Els; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const { board } = model
  const flagged = model.workers.filter(w => w.signals.length > 0).length
  const running = model.workers.filter(w => w.row.status === 'running').length
  const queued = board ? Object.values(board.queue).reduce((n, items) => n + items.length, 0) : 0
  const owner = board?.owner ?? []
  const isWide = model.width >= 44
  return (
    <Box flexDirection="column" gap="sm">
      <Box flexDirection="row" justifyContent="space-between" alignItems="center">
        <Text size="caption" dimColor>
          {board ? `atualizado ${ago(board.at, model.now)}` : 'lendo a fila do GitHub…'}
        </Text>
        <Button key="refresh" label="↻ Atualizar" onPress={() => actions.refresh()} />
      </Box>
      {model.error !== '' && (
        <Box borderStyle="round" borderColor="error" paddingX={1}>
          <Text color="error" size="caption">Não consegui ler a fila: {cut(model.error, model.width * 2)}</Text>
        </Box>
      )}
      {isWide ? (
        <Box flexDirection="row" gap={1}>
          {Stat({ els, value: owner.length, label: 'para você', color: 'warning' })}
          {Stat({ els, value: running, label: 'rodando', color: 'success' })}
          {Stat({ els, value: queued, label: 'na fila' })}
          {Stat({ els, value: flagged, label: 'alertas', color: 'error' })}
        </Box>
      ) : (
        <Text>
          <Text color={owner.length ? 'warning' : undefined} bold>{owner.length}</Text> para você ·{' '}
          <Text color={running ? 'success' : undefined} bold>{running}</Text> rodando · <Text bold>{queued}</Text> na fila ·{' '}
          <Text color={flagged ? 'error' : undefined} bold>{flagged}</Text> alertas
        </Text>
      )}
      {Pipeline({ els, counts: stageCounts(board) })}
      {Section({ els, id: 'owner', title: 'Para você', count: owner.length, model, actions, children: (
        <>
        {owner.length === 0
          ? <Text dimColor>Nada esperando por você.</Text>
          : owner.map(item => OwnerCard({ els, item, model, actions }))}
      </>
      ) })}
      {Section({ els, id: 'workers', title: 'Trabalhadores', count: model.workers.length, model, actions, children: (
        <>
        {model.workers.length === 0
          ? <Text dimColor>Ninguém rodando agora.</Text>
          : model.workers.map(worker => WorkerCard({ els, worker, model, actions }))}
        {board?.running.filter(item => !model.workers.some(w => w.row.description.includes(`#${item.issue}`))).map(item => (
          <Text key={`c-${item.issue}`} size="caption" dimColor>◌ #{item.issue} {item.stage} em outra sessão ({item.by}, {item.age})</Text>
        ))}
      </>
      ) })}
      {Section({ els, id: 'queue', title: 'Fila', count: queued, model, actions, children: (
        <>
        {board ? Queue({ els, board }) : <Text dimColor>…</Text>}
      </>
      ) })}
    </Box>
  )
}

export function Band({ els, model, actions }: { els: Els; model: Model; actions: Actions }) {
  const { Box, Button, Text } = els
  const owner = model.board?.owner.length ?? 0
  const running = model.workers.filter(w => w.row.status === 'running').length
  const flagged = model.workers.filter(w => w.signals.length > 0).length
  const queued = model.board ? Object.values(model.board.queue).reduce((n, items) => n + items.length, 0) : 0
  return (
    <Box flexDirection="row" alignItems="center" columnGap={2}>
      <Text weight="semibold">Esteira</Text>
      {owner > 0 && <Text color="warning">✋ {owner} {owner === 1 ? 'decisão sua' : 'decisões suas'}</Text>}
      {flagged > 0 && <Text color="error">⚠ {flagged} {flagged === 1 ? 'alerta' : 'alertas'}</Text>}
      {owner + flagged + running + queued === 0
        ? <Text dimColor>tudo em dia</Text>
        : (
          <>
            <Text color={running ? 'success' : undefined} dimColor={!running}>● {running} rodando</Text>
            <Text dimColor>{queued} na fila</Text>
          </>
        )}
      {model.error !== '' && <Text color="error">fila ilegível</Text>}
      <Button key="open" label="Abrir painel" onPress={() => actions.openPane()} />
    </Box>
  )
}
