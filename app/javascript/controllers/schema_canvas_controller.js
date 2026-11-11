import { Controller } from "@hotwired/stimulus"

// The project diagram (SchemaCanvas). The server places the cards (a <style> with the CSP nonce, for
// the first paint, and data-x, data-y, set again here through the CSSOM: a Turbo visit may carry a
// nonce the page's CSP does not know) and draws the lines; this pans (drag the
// background, or scroll), zooms (pinch, the buttons, or Ctrl/⌘ + scroll), drags a card on the screen only
// and draws its lines again from where the cards are. Nothing is saved: the view and the moved cards
// last while the project's pages are open (one table to the next keeps them), and Organize puts the
// cards back where the server placed them. The focus on a card off the view brings it in.
const views = new Map()
const MIN = 0.5
const MAX = 1.5
const STEP = 0.1
const MARGIN = 24

export default class extends Controller {
  static targets = ["toolbar", "viewport", "world", "card", "edge", "zoom"]
  static values = { key: String, selected: String }

  initialize() {
    this.pointers = new Map()
  }

  connect() {
    const known = views.has(this.keyValue)
    this.view = views.get(this.keyValue) || { x: 0, y: 0, zoom: 1, moved: {} }
    this.place()
    if (!known) this.#center()
  }

  disconnect() {
    this.resetGesture()
    views.set(this.keyValue, this.view)
  }

  viewportTargetDisconnected() {
    this.resetGesture()
  }

  resetGesture() {
    if (this.drag?.card) delete this.drag.card.dataset.dragging
    this.drag = null
    this.pinch = null
    this.pointers.clear()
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

  // A press on a card drags it after a few pixels. On the background, it pans.
  press(event) {
    if (event.button !== 0 || event.target.closest("button")) return

    const first = this.pointers.values().next().value
    if (first && (first.pointerType !== "touch" || event.pointerType !== "touch")) return

    this.pointers.set(event.pointerId, event)
    if (!first) {
      const card = event.target.closest("[data-schema-canvas-target=card]")
      this.drag = { start: event, view: { ...this.view }, card, position: card && this.#position(card) }
    } else {
      if (this.drag?.card) delete this.drag.card.dataset.dragging
      this.drag = null
      if (this.pointers.size === 2) {
        this.viewportTarget.setPointerCapture(first.pointerId)
        this.#startPinch()
      }
      this.viewportTarget.setPointerCapture(event.pointerId)
    }
  }

  move(event) {
    if (!this.pointers.has(event.pointerId)) return

    this.pointers.set(event.pointerId, event)
    if (this.pinch) {
      const { x, y, distance } = this.#pinchPoints()
      this.view.x += x - this.pinch.x
      this.view.y += y - this.pinch.y
      this.#zoomAt(this.pinch.zoom * distance / this.pinch.distance, x, y)
      this.pinch.x = x
      this.pinch.y = y
    } else if (this.drag) {
      this.#moveDrag(event)
    }
  }

  release(event) {
    if (!this.pointers.delete(event.pointerId)) return

    if (this.drag?.card) delete this.drag.card.dataset.dragging
    this.drag = null
    if (this.pointers.size >= 2) this.#startPinch()
    else this.pinch = null
  }

  #moveDrag(event) {
    const { start, view, card, position } = this.drag
    const dx = event.clientX - start.clientX
    const dy = event.clientY - start.clientY
    if (!this.drag.active) {
      if (Math.hypot(dx, dy) < 4) return

      this.drag.active = true
      // A captured release lands on the viewport, so a drag does not follow a card link.
      this.viewportTarget.setPointerCapture(event.pointerId)
    }

    if (card) {
      card.dataset.dragging = ""
      const x = position[0] + dx / this.view.zoom
      const y = position[1] + dy / this.view.zoom
      this.view.moved[card.dataset.id] = [x, y]
      card.style.left = `${x}px`
      card.style.top = `${y}px`
      this.edgeTargets.filter((edge) => edge.dataset.from === card.dataset.id || edge.dataset.to === card.dataset.id).forEach((edge) => this.#route(edge))
    } else {
      this.view.x = view.x + dx
      this.view.y = view.y + dy
      this.#apply()
    }
  }

  #startPinch() {
    const { x, y, distance } = this.#pinchPoints()
    this.pinch = { x, y, distance: Math.max(1, distance), zoom: this.view.zoom }
  }

  #pinchPoints() {
    const [first, second] = this.pointers.values()
    const box = this.viewportTarget.getBoundingClientRect()
    return {
      x: (first.clientX + second.clientX) / 2 - box.left,
      y: (first.clientY + second.clientY) / 2 - box.top,
      distance: Math.hypot(first.clientX - second.clientX, first.clientY - second.clientY)
    }
  }

  reveal(event) {
    if (event.target.closest("[data-schema-canvas-target=card]")) this.#bringIn(event.target)
  }

  get #selected() {
    return this.cardTargets.find((card) => card.dataset.id === this.selectedValue)
  }

  #bringIn(element) {
    if (!this.hasViewportTarget) return

    const view = this.viewportTarget.getBoundingClientRect()
    const top = this.toolbarTarget.getBoundingClientRect().bottom + MARGIN / 2
    const box = element.getBoundingClientRect()
    if (box.left < view.left) this.view.x += view.left - box.left + MARGIN
    else if (box.right > view.right) this.view.x -= Math.min(box.right - view.right + MARGIN, box.left - view.left - MARGIN)
    if (box.top < top) this.view.y += top - box.top
    else if (box.bottom > view.bottom) this.view.y -= Math.min(box.bottom - view.bottom + MARGIN, box.top - top)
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
    const percentage = `${Math.round(this.view.zoom * 100)}%`
    if (this.hasZoomTarget && this.zoomTarget.textContent !== percentage) this.zoomTarget.textContent = percentage
  }
}
