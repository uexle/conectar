import { expect, test } from 'claude-code/testing'

import { hairline, progressBar, segmentBar, segmentCells } from '../hooks/bars'
import { FLOW, STAGE } from '../hooks/palette'

test('the flow strip draws one piece per stage that has work, in flow order, and an empty queue is just the track', () => {
  const svg = segmentBar([{ n: 3, color: '#111111' }, { n: 0, color: '#222222' }, { n: 9, color: '#333333' }], 300)
  expect(svg).toContain('width="300"')
  expect(svg).toContain('#111111')
  expect(svg).not.toContain('#222222')
  expect(svg.indexOf('#111111')).toBeLessThan(svg.indexOf('#333333'))
  expect(segmentBar([{ n: 0, color: '#111111' }], 300)).not.toContain('#111111')
})

test('a stage with a single issue stays visible next to a big one', () => {
  const svg = segmentBar([{ n: 1, color: '#aa0000' }, { n: 200, color: '#00aa00' }], 300)
  const width = Number(/width="([\d.]+)"[^>]*fill="#aa0000"/.exec(svg)?.[1])
  expect(width).toBeGreaterThanOrEqual(5)
})

test('the strips are drawn in the pixels they are shown in, so nothing is stretched', () => {
  const svg = segmentBar([{ n: 1, color: '#aa0000' }, { n: 2, color: '#00aa00' }], 640)
  expect(svg).toContain('viewBox="0 0 640 3"')
  expect(svg).not.toContain('preserveAspectRatio')
  expect(progressBar(0.5, '#ff0000', 640)).toContain('viewBox="0 0 640 3"')
})

test('the progress bar clamps to the track and never leaks markup from its label', () => {
  expect(progressBar(2, '#ff0000', 300)).toContain('width="300"')
  expect(progressBar(-1, '#ff0000', 300)).toContain('width="3"')
  expect(progressBar(0.5, '#ff0000', 300)).toContain('50% do orçamento')
})

test('terminal cells add up to the width, and every stage with work keeps at least one', () => {
  for (const cells of [10, 24, 80]) {
    const out = segmentCells([{ n: 1, color: 'a' }, { n: 40, color: 'b' }, { n: 3, color: 'c' }], cells)
    expect(out.reduce((n, c) => n + c.width, 0)).toBe(cells)
    expect(out.every(c => c.width >= 1)).toBe(true)
  }
  expect(segmentCells([], 20)).toEqual([])
})

test('each stage has its own color, and the flow lists every stage once', () => {
  const colors = FLOW.map(key => STAGE[key].color)
  expect(new Set(colors).size).toBe(colors.length)
  expect(new Set(FLOW).size).toBe(Object.keys(STAGE).length)
})

test('the hairline is one pixel tall and as wide as it is asked', () => {
  expect(hairline(280)).toContain('viewBox="0 0 280 1"')
})
