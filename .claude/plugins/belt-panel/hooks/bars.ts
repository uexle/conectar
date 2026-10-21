// Traços finos em SVG (o resto do painel é texto nativo). Desenhados em pixels, na largura que o painel tem:
// assim os cantos arredondados e os vãos não são esticados pelo app.
export type Piece = { n: number; color: string }

const svg = (w: number, h: number, body: string, alt: string) =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" role="img" aria-label="${alt.replace(/[&<>"]/g, '')}">${body}</svg>`

const track = (w: number, h: number) => `<rect width="${w}" height="${h}" rx="${h / 2}" fill="#888780" fill-opacity="0.22"/>`

// Fluxo inteiro num traço: um trecho por etapa, proporcional ao que há nela (mínimo visível), com vão entre eles.
export function segmentBar(pieces: Piece[], w: number, h = 3): string {
  const used = pieces.filter(p => p.n > 0)
  const total = used.reduce((n, p) => n + p.n, 0)
  if (total === 0) return svg(w, h, track(w, h), 'fila vazia')
  const gap = 3
  const room = w - gap * (used.length - 1)
  const raw = used.map(p => Math.max(8, (p.n / total) * room))
  const scale = room / raw.reduce((a, b) => a + b, 0)
  let x = 0
  const rects = used.map((p, i) => {
    const width = (raw[i] ?? 0) * scale
    const out = `<rect x="${x.toFixed(1)}" width="${width.toFixed(1)}" height="${h}" rx="${h / 2}" fill="${p.color}"/>`
    x += width + gap
    return out
  })
  return svg(w, h, rects.join(''), `fila: ${used.length} etapas com trabalho`)
}

// Tempo gasto contra o orçamento: trilho esmaecido e preenchimento até `ratio` (1 = estourou).
export function progressBar(ratio: number, color: string, w: number, h = 3): string {
  const r = Math.max(0, Math.min(1, ratio))
  const fill = Math.max(h, Math.round(w * r))
  return svg(w, h, `${track(w, h)}<rect width="${fill}" height="${h}" rx="${h / 2}" fill="${color}"/>`, `${Math.round(r * 100)}% do orçamento de tempo`)
}

// Fio de 1 px entre itens de uma lista.
export const hairline = (w: number) => svg(w, 1, `<rect width="${w}" height="1" fill="#888780" fill-opacity="0.28"/>`, '')

// Mesma barra no terminal: `cells` caracteres, distribuídos pelo maior resto, nenhuma etapa com trabalho some.
export function segmentCells(pieces: Piece[], cells: number): { color: string; width: number }[] {
  const used = pieces.filter(p => p.n > 0)
  const total = used.reduce((n, p) => n + p.n, 0)
  if (total === 0 || cells <= 0) return []
  cells = Math.max(cells, used.length)
  const base = used.map(p => Math.max(1, Math.floor((p.n / total) * cells)))
  let spare = cells - base.reduce((a, b) => a + b, 0)
  const order = used.map((p, i) => ({ i, rest: (p.n / total) * cells - Math.floor((p.n / total) * cells) })).sort((a, b) => b.rest - a.rest)
  for (let k = 0; spare > 0 && order.length; k = (k + 1) % order.length) {
    base[order[k]?.i ?? 0] = (base[order[k]?.i ?? 0] ?? 0) + 1
    spare -= 1
  }
  while (spare < 0) {
    const j = base.indexOf(Math.max(...base))
    base[j] = (base[j] ?? 1) - 1
    spare += 1
  }
  return used.map((p, i) => ({ color: p.color, width: base[i] ?? 1 }))
}
