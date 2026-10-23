import { expect, test } from 'claude-code/testing'

import type { AgentRow } from '../types'
import { emptyStats, LIMITS, offPathReason, record, signals } from '../hooks/watch'

const builder: AgentRow = { id: 'a1', name: 'w1', type: 'belt-builder', description: '#12 develop', status: 'running', model: 'sonnet' }
const bash = (command: string) => ({ tool: 'Bash', input: { command } })

test('the same failing command three times is a loop; varying timestamps do not hide it', async () => {
  let s = emptyStats(0)
  for (const t of [1, 2, 3]) s = record(s, 'belt-builder', bash(`bin/rails test --seed 1700000${t}000`), true, t, 'Exit code 1')
  const kinds = signals(s, builder, 4).map(x => x.kind)
  expect(kinds).toContain('loop')
  expect(kinds).not.toContain('errors')
})

test('a passing call resets the error streak', async () => {
  let s = emptyStats(0)
  for (let i = 0; i < LIMITS.errorStreak - 1; i++) s = record(s, 'belt-builder', bash(`cmd ${i}`), true, i, 'boom')
  s = record(s, 'belt-builder', bash('ok'), false, 10, '')
  s = record(s, 'belt-builder', bash('again'), true, 11, 'boom')
  expect(s.consecutiveFails).toBe(1)
  expect(signals(s, builder, 12).map(x => x.kind)).not.toContain('errors')
})

test('stall and slow need a running agent', async () => {
  const s = emptyStats(0)
  const later = LIMITS.slowMs + 1
  expect(signals(s, builder, later).map(x => x.kind)).toEqual(['stall', 'slow'])
  expect(signals(s, { ...builder, status: 'completed' }, later)).toEqual([])
})

test('the reviewer has the shorter budget', async () => {
  const s = record(emptyStats(0), 'belt-reviewer', bash('gh pr diff 1'), false, LIMITS.slowReviewMs, '')
  const kinds = signals(s, { ...builder, type: 'belt-reviewer' }, LIMITS.slowReviewMs + 1).map(x => x.kind)
  expect(kinds).toEqual(['slow'])
})

test('off-path: builder editing the main checkout, pushes to protected branches, merges', async () => {
  expect(offPathReason('belt-builder', { tool: 'Edit', input: { file_path: '/home/u/tcc/app/models/x.rb' } })).toBeDefined()
  expect(offPathReason('belt-builder', { tool: 'Edit', input: { file_path: '/home/u/tcc/.agents/worktrees/12/app/x.rb' } })).toBeUndefined()
  expect(offPathReason('belt-builder', bash('git push origin deploy'))).toBe('push para main/deploy')
  expect(offPathReason('belt-builder', bash('git push -f origin feat/12-x'))).toBe('force-push')
  expect(offPathReason('belt-builder', bash('git push origin feat/12-fix-main-menu'))).toBeUndefined()
  expect(offPathReason('belt-builder', bash('git push origin HEAD:main'))).toBe('push para main/deploy')
  expect(offPathReason('belt-reviewer', bash('gh pr merge 3 --merge'))).toBe('worker tentou mergear')
  expect(offPathReason('belt-builder', bash('git push -u origin feat/12-x'))).toBeUndefined()
})

test('churn counts edits per file', async () => {
  let s = emptyStats(0)
  const edit = { tool: 'Edit', input: { file_path: '/w/.agents/worktrees/1/app/a.rb' } }
  for (let i = 0; i < LIMITS.churnEdits; i++) s = record(s, 'belt-builder', edit, false, i, '')
  expect(signals(s, builder, 9).map(x => x.kind)).toEqual(['churn'])
})
