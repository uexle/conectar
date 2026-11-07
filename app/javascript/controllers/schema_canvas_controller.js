import { Controller } from "@hotwired/stimulus"

// The project diagram (SchemaCanvas). The server places the cards (a <style> with the CSP nonce, for
// the first paint, and data-x, data-y, set again here through the CSSOM: a Turbo visit may carry a
// nonce the page's CSP does not know) and draws the lines; this pans (drag the
// background, or scroll), zooms (the buttons, or Ctrl/⌘ + scroll), drags a card on the screen only
// and draws its lines again from where the cards are. Nothing is saved: the view and the moved cards
// last while the project's pages are open (one table to the next keeps them), and Organize puts the
// cards back where the server placed them. The focus on a card off the view brings it in.
const views = new Map()
const MIN = 0.5
const MAX = 1.5
const STEP = 0.1
const MARGIN = 24
// The band under the toolbar (Organize, zoom), where a card would sit beneath the buttons.
const TOP = 64

export default class extends Controller {
  static targets = ["viewport", "world", "card", "edge", "zoom"]
  static values = { key: String, selected: String }

  connect() {
    const known = views.has(this.keyValue)
    this.view = views.get(this.keyValue) || { x: 0, y: 0, zoom: 1, moved: {} }
    this.place()
    if (!known) this.#center()
  }

  disconnect() {
    views.set(this.keyValue, this.view)
  }

  place() {
    if (!this.hasWorldTarget) return

    this.worldTarget.style.width = `${this.worldTarget.dataset.width}px`
    this.worldTarget.style.height = `${this.worldTarget.dataset.height}px`
    this.cardTargets.forEach((card) => {
      const [x, y] = this.#position(card)
      card.style.left = `${x}px`
      card.style.top = `${y}px`
    })
    this.edgeTargets.forEach((edge) => this.#route(edge))
    this.#apply()
    // A save can move the open table (a new relation puts it in another column): it stays in view.
    if (this.#selected) this.#bringIn(this.#selected)
  }

  organize() {
    this.view = { x: 0, y: 0, zoom: 1, moved: {} }
    this.place()
    this.#center()
  }

  zoomIn() {
    this.#zoomAt(this.view.zoom + STEP)
  }

  zoomOut() {
    this.#zoomAt(this.view.zoom - STEP)
  }

  wheel(event) {
    if (!this.hasViewportTarget) return

    event.preventDefault()
    if (event.ctrlKey || event.metaKey) {
      const box = this.viewportTarget.getBoundingClientRect()
      this.#zoomAt(this.view.zoom * (event.deltaY < 0 ? 1.1 : 1 / 1.1), event.clientX - box.left, event.clientY - box.top)
    } else {
      this.view.x -= event.deltaX
      this.view.y -= event.deltaY
      this.#apply()
    }
  }

  // A press on a card drags it (past a few pixels: a click stays a click); anywhere else pans.
  press(event) {
    if (event.button !== 0 || event.target.closest("button")) return

    const card = event.target.closest("[data-schema-canvas-target=card]")
    const start = { x: event.clientX, y: event.clientY, view: { ...this.view }, card: card && this.#position(card) }
    let dragging = false

    const move = (moved) => {
      const dx = moved.clientX - start.x
      const dy = moved.clientY - start.y
      if (!dragging && Math.hypot(dx, dy) < 4) return

      dragging = true
      if (card) {
        card.dataset.dragging = ""
        this.view.moved[card.dataset.id] = [start.card[0] + dx / this.view.zoom, start.card[1] + dy / this.view.zoom]
        card.style.left = `${this.view.moved[card.dataset.id][0]}px`
        card.style.top = `${this.view.moved[card.dataset.id][1]}px`
        this.edgeTargets.filter((edge) => edge.dataset.from === card.dataset.id || edge.dataset.to === card.dataset.id).forEach((edge) => this.#route(edge))
      } else {
        this.view.x = start.view.x + dx
        this.view.y = start.view.y + dy
        this.#apply()
      }
    }
    const up = () => {
      window.removeEventListener("pointermove", move)
      if (card) delete card.dataset.dragging
      if (!dragging) return

      // The click that ends a drag does not follow the link.
      const swallow = (click) => { click.preventDefault(); click.stopPropagation() }
      window.addEventListener("click", swallow, { capture: true, once: true })
      setTimeout(() => window.removeEventListener("click", swallow, { capture: true }), 0)
    }
    window.addEventListener("pointermove", move)
    window.addEventListener("pointerup", up, { once: true })
  }

  reveal(event) {
    const card = event.target.closest("[data-schema-canvas-target=card]")
    if (card) this.#bringIn(card)
  }

  get #selected() {
    return this.cardTargets.find((card) => card.dataset.id === this.selectedValue)
  }

  #bringIn(card) {
    if (!this.hasViewportTarget) return

    const view = this.viewportTarget.getBoundingClientRect()
    const box = card.getBoundingClientRect()
    if (box.left < view.left) this.view.x += view.left - box.left + MARGIN
    else if (box.right > view.right) this.view.x -= Math.min(box.right - view.right + MARGIN, box.left - view.left - MARGIN)
    if (box.top < view.top + TOP) this.view.y += view.top + TOP - box.top
    else if (box.bottom > view.bottom) this.view.y -= Math.min(box.bottom - view.bottom + MARGIN, box.top - view.top - TOP)
    this.#apply()
  }

  #position(card) {
    return this.view.moved[card.dataset.id] || [Number(card.dataset.x), Number(card.dataset.y)]
  }

  // The same route the server draws, from the cards as they are now: out of the side facing the
  // target, along the gap, into the target's header.
  #route(edge) {
    const source = this.#box(edge.dataset.from)
    const target = this.#box(edge.dataset.to)
    if (!source || !target) return

    const row = source.card.querySelector(`[data-row="${edge.dataset.row}"]`)
    const y1 = source.y + (row ? row.offsetTop + row.offsetHeight / 2 : source.header / 2)
    const y2 = target.y + target.header / 2
    let d, x2
    if (source.card === target.card) {
      x2 = source.right
      d = `M${source.right} ${y1} H${source.right + 20} V${y2} H${x2}`
    } else if (target.right <= source.x) {
      x2 = target.right
      d = `M${source.x} ${y1} H${(target.right + source.x) / 2} V${y2} H${x2}`
    } else if (target.x >= source.right) {
      x2 = target.x
      d = `M${source.right} ${y1} H${(source.right + target.x) / 2} V${y2} H${x2}`
    } else {
      x2 = target.right
      d = `M${source.right} ${y1} H${Math.max(source.right, target.right) + 24} V${y2} H${x2}`
    }
    edge.querySelector("path").setAttribute("d", d)
    const dot = edge.querySelector("circle")
    dot.setAttribute("cx", x2)
    dot.setAttribute("cy", y2)
  }

  #box(id) {
    const card = this.cardTargets.find((candidate) => candidate.dataset.id === id)
    if (!card) return null

    const [x, y] = this.#position(card)
    return { card, x, y, right: x + card.offsetWidth, header: card.firstElementChild.offsetHeight }
  }

  #zoomAt(zoom, cx, cy) {
    if (!this.hasViewportTarget) return

    const next = Math.round(Math.min(MAX, Math.max(MIN, zoom)) * 100) / 100
    const x = cx ?? this.viewportTarget.clientWidth / 2
    const y = cy ?? this.viewportTarget.clientHeight / 2
    this.view.x = x - ((x - this.view.x) * next) / this.view.zoom
    this.view.y = y - ((y - this.view.y) * next) / this.view.zoom
    this.view.zoom = next
    this.#apply()
  }

  // The open table in the middle of the view; with none, the diagram from its top left corner.
  #center() {
    const card = this.#selected
    if (!card || !this.hasViewportTarget) return

    const [x, y] = this.#position(card)
    this.view.x = Math.min(0, this.viewportTarget.clientWidth / 2 - (x + card.offsetWidth / 2))
    this.view.y = Math.min(0, this.viewportTarget.clientHeight / 2 - (y + card.offsetHeight / 2))
    this.#apply()
  }

  #apply() {
    if (this.hasWorldTarget) this.worldTarget.style.transform = `translate(${this.view.x}px, ${this.view.y}px) scale(${this.view.zoom})`
    if (this.hasZoomTarget) this.zoomTarget.textContent = `${Math.round(this.view.zoom * 100)}%`
  }
}
