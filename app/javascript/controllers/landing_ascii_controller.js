import { Controller } from "@hotwired/stimulus"

const RAMP = " .,:;-=+*#"
const FRAME_MS = 1000 / 30
const POINTER_RADIUS = 170

export default class extends Controller {
  static targets = ["canvas"]
  static values = { full: Boolean }

  connect() {
    this.ctx = this.canvasTarget.getContext("2d")
    if (!this.ctx) return

    this.started = performance.now()
    this.pointer = { x: 0, y: 0, strength: 0 }
    this.motion = matchMedia("(prefers-reduced-motion: reduce)")
    this.systemTheme = matchMedia("(prefers-color-scheme: dark)")
    this.desktop = matchMedia("(min-width: 64rem)")
    this.sync = () => this.visibility()
    this.systemTheme.addEventListener("change", this.sync)
    this.themeObserver = new MutationObserver(this.sync)
    this.themeObserver.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] })
    this.motion.addEventListener("change", this.sync)
    this.intersection = new IntersectionObserver(([entry]) => {
      this.visible = entry.isIntersecting
      this.visibility()
    })
    this.intersection.observe(this.element)
    this.resize = new ResizeObserver(() => this.refresh())
    this.resize.observe(this.element)
    document.fonts.ready.then(() => {
      if (this.element.isConnected) this.refresh()
    })
  }

  disconnect() {
    this.intersection?.disconnect()
    this.resize?.disconnect()
    this.themeObserver?.disconnect()
    this.systemTheme?.removeEventListener("change", this.sync)
    this.motion?.removeEventListener("change", this.sync)
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  point(event) {
    if (!this.visible || this.motion?.matches || event.pointerType !== "mouse") return

    const bounds = this.element.getBoundingClientRect()
    const x = event.clientX - bounds.left
    const y = event.clientY - bounds.top
    this.destination = x >= 0 && x <= bounds.width && y >= 0 && y <= bounds.height ? { x, y } : null
  }

  leave(event) {
    if (!event.relatedTarget) this.destination = null
  }

  visibility() {
    if (!this.ctx) return

    cancelAnimationFrame(this.frame)
    this.frame = null
    if (!this.visible || document.hidden) {
      this.destination = null
      this.pointer.strength = 0
      return
    }

    const style = getComputedStyle(this.element)
    this.dark = style.colorScheme === "dark"
    this.ctx.fillStyle = style.color
    this.#draw(performance.now())
    if (!this.motion.matches) this.frame = requestAnimationFrame(this.tick)
  }

  refresh() {
    if (!this.ctx) return

    const { width, height } = this.element.getBoundingClientRect()
    const ratio = Math.min(devicePixelRatio, 2)
    this.canvasTarget.width = Math.round(width * ratio)
    this.canvasTarget.height = Math.round(height * ratio)
    this.ctx.setTransform(ratio, 0, 0, ratio, 0, 0)
    this.ctx.font = (this.desktop.matches ? "11px " : "10px ") + getComputedStyle(this.element).getPropertyValue("--ui-font-mono")
    this.ctx.textBaseline = "top"
    this.lineHeight = this.desktop.matches ? 13 : 12
    this.width = width
    this.height = height
    this.cellWidth = this.ctx.measureText("M").width
    if (this.visible) this.visibility()
  }

  tick = (now) => {
    if (now - this.rendered >= FRAME_MS - 1) this.#draw(now)
    this.frame = requestAnimationFrame(this.tick)
  }

  #draw(now) {
    if (!this.cellWidth) return

    const ctx = this.ctx
    const still = this.motion.matches
    const time = still ? 9 : (now - this.started) / 1000 + 9
    const pointer = this.pointer
    const goal = this.destination
    if (goal) {
      const ease = pointer.strength < 0.02 ? 1 : 0.22
      pointer.x += (goal.x - pointer.x) * ease
      pointer.y += (goal.y - pointer.y) * ease
    }
    pointer.strength += ((goal && !still ? 1 : 0) - pointer.strength) * 0.17
    const start = this.desktop.matches && !this.fullValue ? Math.floor(this.width * 0.36 / this.cellWidth) : 0
    const columns = Math.ceil(this.width / this.cellWidth)
    const rows = Math.ceil(this.height / this.lineHeight)

    ctx.clearRect(0, 0, this.width, this.height)
    for (let row = 0; row < rows; row++) {
      const top = row * this.lineHeight
      const phase = Math.sin(row * 0.17 - time * 0.64)
      const dy = top - pointer.y
      for (let column = start; column < columns; column++) {
        const left = column * this.cellWidth
        const u = column * 0.074
        let reaction = 0
        if (pointer.strength > 0.01 && Math.abs(dy) < POINTER_RADIUS && Math.abs(left - pointer.x) < POINTER_RADIUS) {
          const distance = Math.hypot(left - pointer.x, dy) / POINTER_RADIUS
          const falloff = Math.max(0, 1 - distance)
          reaction = pointer.strength * falloff * (0.52 + 0.22 * Math.cos(distance * 13 - time * 3))
        }

        const wave = Math.sin(u + phase * 1.3 + row * 0.12 - time * 0.72)
        const ripples = Math.sin(2.1 * u - row * 0.24 + time * 0.57)
        const grain = Math.sin(u * 4.7 + row * 0.63 + time * 0.37)
        const strength = Math.max(0, Math.min(1, 0.35 + 0.25 * wave + 0.16 * ripples + 0.12 * grain + reaction))
        const glyph = RAMP[Math.round(strength * (RAMP.length - 1))]
        if (glyph === " ") continue

        ctx.globalAlpha = this.dark ? 0.08 + strength * 0.39 : 0.13 + strength * 0.52
        ctx.fillText(glyph, left, top)
      }
    }

    this.rendered = now
    if (this.canvasTarget.hidden) this.canvasTarget.hidden = false
  }
}
