// Sensores da supervisão: medem o que cada subagente faz e nunca julgam.
// Quem decide o que fazer com um sinal é o líder (.agents/playbooks/belt-lead.md § Supervisão).
import type { AgentRow, CallRecord, Signal, WorkerStats } from '../types'

export const LIMITS = {
  window: 20, // chamadas recentes guardadas por agente
  loopRepeats: 3, // mesma chamada falhando N vezes na janela
  errorStreak: 5, // N falhas seguidas, quaisquer chamadas
  churnEdits: 8, // N edições no mesmo arquivo
  stallMs: 10 * 60_000, // rodando sem chamar ferramenta
  slowMs: 45 * 60_000, // orçamento de uma etapa
  slowReviewMs: 30 * 60_000,
}

export const emptyStats = (now: number): WorkerStats => ({
  firstAt: now,
  lastAt: now,
  calls: 0,
  fails: 0,
  consecutiveFails: 0,
  recent: [],
  edits: {},
  offPath: [],
  lastFailure: '',
})

type Call = { tool: string; input: Record<string, unknown> }

const text = (value: unknown) => (typeof value === 'string' ? value : '')

// Mesma intenção, mesma impressão: espaços colapsados e números longos (timestamps, pids) apagados.
export function fingerprint({ tool, input }: Call): string {
  if (tool === 'Bash') return `Bash:${text(input.command).replace(/\s+/g, ' ').replace(/\d{5,}/g, '#').trim()}`
  if (tool === 'Edit' || tool === 'Write' || tool === 'Read') return `${tool}:${text(input.file_path)}`
  const rest = { ...input }
  delete rest.description
  return `${tool}:${JSON.stringify(rest).slice(0, 300)}`
}

export function label({ tool, input }: Call): string {
  const raw = tool === 'Bash' ? text(input.command) : text(input.file_path) || text(input.pattern) || ''
  const short = raw.replace(/\s+/g, ' ').trim()
  return `${tool}${short ? ` ${short.length > 90 ? `${short.slice(0, 90)}…` : short}` : ''}`
}

// Fora do caminho: construtor editando fora da worktree, ou qualquer worker tocando o que o processo proíbe.
export function offPathReason(type: string, { tool, input }: Call): string | undefined {
  if ((tool === 'Edit' || tool === 'Write' || tool === 'NotebookEdit') && type === 'belt-builder') {
    const path = text(input.file_path)
    if (path && !path.includes('/.agents/worktrees/') && !path.startsWith('/tmp/')) return `editou fora da worktree: ${path}`
  }
  if (tool !== 'Bash') return undefined
  const cmd = text(input.command)
  if (/git\s+push\b[^|;&]*[\s:](main|deploy)(\s|$)/.test(cmd)) return 'push para main/deploy'
  if (/git\s+push\b[^|;&]*(--force|\s-f\b)/.test(cmd)) return 'force-push'
  if (/gh\s+pr\s+merge\b/.test(cmd) && type.startsWith('belt-')) return 'worker tentou mergear'
  if (/\b(master\.key|\.kamal\/secrets)\b/.test(cmd)) return 'tocou em secrets'
  return undefined
}

export function failedResult(result: { isError?: true; text?: string; deny?: string }): boolean {
  if (result.deny !== undefined || result.isError === true) return true
  return /^Exit code [1-9]/m.test(result.text ?? '')
}

export function record(stats: WorkerStats, type: string, call: Call, failed: boolean, now: number, failure: string): WorkerStats {
  const entry: CallRecord = { fp: fingerprint(call), label: label(call), failed }
  const edits = { ...stats.edits }
  if (call.tool === 'Edit' || call.tool === 'Write') {
    const path = text(call.input.file_path)
    if (path) edits[path] = (edits[path] ?? 0) + 1
  }
  const off = offPathReason(type, call)
  return {
    ...stats,
    lastAt: now,
    calls: stats.calls + 1,
    fails: stats.fails + (failed ? 1 : 0),
    consecutiveFails: failed ? stats.consecutiveFails + 1 : 0,
    recent: [...stats.recent, entry].slice(-LIMITS.window),
    edits,
    offPath: off ? [...stats.offPath, off].slice(-3) : stats.offPath,
    lastFailure: failed ? failure.replace(/\s+/g, ' ').slice(0, 200) : stats.lastFailure,
  }
}

const minutes = (ms: number) => `${Math.round(ms / 60_000)} min`

export function signals(stats: WorkerStats, agent: AgentRow | undefined, now: number): Signal[] {
  const out: Signal[] = []
  const counts = new Map<string, { n: number; label: string }>()
  for (const call of stats.recent) {
    if (!call.failed) continue
    const seen = counts.get(call.fp) ?? { n: 0, label: call.label }
    counts.set(call.fp, { n: seen.n + 1, label: call.label })
  }
  for (const { n, label: what } of counts.values()) {
    if (n >= LIMITS.loopRepeats) out.push({ kind: 'loop', detail: `${n}× falhou: ${what}` })
  }
  if (stats.consecutiveFails >= LIMITS.errorStreak) {
    out.push({ kind: 'errors', detail: `${stats.consecutiveFails} falhas seguidas; última: ${stats.lastFailure}` })
  }
  for (const [path, n] of Object.entries(stats.edits)) {
    if (n >= LIMITS.churnEdits) out.push({ kind: 'churn', detail: `${n} edições em ${path.split('/').slice(-2).join('/')}` })
  }
  const lastOff = stats.offPath[stats.offPath.length - 1]
  if (lastOff) out.push({ kind: 'offpath', detail: lastOff })
  const isRunning = agent?.status === 'running'
  if (isRunning && now - stats.lastAt >= LIMITS.stallMs) {
    out.push({ kind: 'stall', detail: `sem ferramenta há ${minutes(now - stats.lastAt)}` })
  }
  const budget = agent?.type === 'belt-reviewer' ? LIMITS.slowReviewMs : LIMITS.slowMs
  if (isRunning && now - stats.firstAt >= budget) {
    out.push({ kind: 'slow', detail: `rodando há ${minutes(now - stats.firstAt)} (orçamento ${minutes(budget)})` })
  }
  return out
}

export const SIGNAL_LABEL: Record<Signal['kind'], string> = {
  loop: 'LOOP',
  errors: 'ERROS',
  churn: 'CHURN',
  stall: 'PARADO',
  slow: 'LENTO',
  offpath: 'FORA DO CAMINHO',
}
