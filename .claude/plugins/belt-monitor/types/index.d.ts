export type BoardItem = {
  issue: number
  title: string
  url: string
  lane: string
  kind?: 'merge' | 'attention' | 'question' | 'learn'
  pr?: number
  checks?: string
  would_auto?: string
  human_reasons?: string[]
  reason?: string
  question?: string
  count?: number
  open?: number
  waiting?: number
  stage?: string
  by?: string
  age?: string
  blocked_by?: number[]
}

export type Board = {
  at: string
  owner: BoardItem[]
  running: BoardItem[]
  queue: Record<string, BoardItem[]>
  waiting: BoardItem[]
  unfinalized: BoardItem[]
  programs?: BoardItem[]
  learn_pending: number
}

export type CallRecord = { fp: string; label: string; failed: boolean }

export type WorkerStats = {
  firstAt: number
  lastAt: number
  calls: number
  fails: number
  consecutiveFails: number
  recent: CallRecord[]
  edits: Record<string, number>
  offPath: string[]
  lastFailure: string
}

export type AgentRow = {
  id: string
  name: string
  type: string
  description: string
  status: string
  model: string
}

export type SignalKind = 'loop' | 'errors' | 'churn' | 'stall' | 'slow' | 'offpath'

export type Signal = { kind: SignalKind; detail: string }

declare module 'claude-code' {
  interface PluginState {
    'belt-monitor': {
      board: Board | null
      boardError: string
      workers: Record<string, WorkerStats>
      agents: AgentRow[]
      alerted: string[]
      collapsed: Record<string, boolean>
      models: Record<string, string>
    }
  }
}
