// Traços finos em SVG (o resto do painel é texto nativo). Largura 100% do espaço que o painel tiver:
// o desenho não leva texto, então esticar na horizontal não distorce nada.
export type Piece = { n: number; color: string }

const wrap = (h: number, body: string, alt: string) =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="100%" height="${h}" viewBox="0 0 300 ${h}" preserveAspectRatio="none" role="img" aria-label="${alt.replace(/[&<>"]/g, '')}">${body}</svg>`

const TRACK = '<rect width="300" height="H" rx="R" fill="#888780" fill-opacity="0.22"/>'

// Fluxo inteiro num traço: um trecho por etapa, proporcional ao que há nela (mínimo visível), com vão entre eles.
export function segmentBar(pieces: Piece[], h = 3): string {
  const used = pieces.filter(p => p.n > 0)
  const total = used.reduce((n, p) => n + p.n, 0)
  if (total === 0) return wrap(h, TRACK.replace('H', String(h)).replace('R', String(h / 2)), 'fila vazia')
  const gap = 3
  const room = 300 - gap * (used.length - 1)
  const raw = used.map(p => Math.max(6, (p.n / total) * room))
  const scale = room / raw.reduce((a, b) => a + b, 0)
  let x = 0
  const rects = used.map((p, i) => {
    const w = (raw[i] ?? 0) * scale
    const out = `<rect x="${x.toFixed(1)}" width="${w.toFixed(1)}" height="${h}" rx="${h / 2}" fill="${p.color}"/>`
    x += w + gap
    return out
  })
  return wrap(h, rects.join(''), `fila: ${used.length} etapas com trabalho`)
}

// Tempo gasto contra o orçamento: trilho esmaecido e preenchimento até `ratio` (1 = estourou).
export function progressBar(ratio: number, color: string, h = 3): string {
  const r = Math.max(0, Math.min(1, ratio))
  const w = Math.max(h, Math.round(300 * r))
  return wrap(h, `${TRACK.replace('H', String(h)).replace('R', String(h / 2))}<rect width="${w}" height="${h}" rx="${h / 2}" fill="${color}"/>`, `${Math.round(r * 100)}% do orçamento de tempo`)
}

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
