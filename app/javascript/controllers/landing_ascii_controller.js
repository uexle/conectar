import { Controller } from "@hotwired/stimulus"

const RAMP = " .:-=+*#"
const LINE_HEIGHT = 16
const FRAME_MS = 66
const POINTER_RADIUS = 120

export default class extends Controller {
  static targets = ["canvas"]

  connect() {
    this.ctx = this.canvasTarget.getContext("2d")
    if (!this.ctx) return

    this.started = performance.now()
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
    clearTimeout(this.timer)
  }

  point(event) {
    if (this.visible && !this.motion?.matches && event.pointerType === "mouse") {
      this.pointer = [event.clientX, event.clientY]
    }
  }

  visibility() {
    if (!this.ctx) return

    clearTimeout(this.timer)
    if (this.visible && !document.hidden) this.#frame()
  }

  refresh() {
    if (!this.ctx) return

    const { width, height } = this.element.getBoundingClientRect()
    const ratio = Math.min(devicePixelRatio, 2)
    this.canvasTarget.width = Math.round(width * ratio)
    this.canvasTarget.height = Math.round(height * ratio)
    this.ctx.setTransform(ratio, 0, 0, ratio, 0, 0)
    this.ctx.font = "13px " + getComputedStyle(this.element).getPropertyValue("--ui-font-mono")
    this.width = width
    this.height = height
    this.cellWidth = this.ctx.measureText("M").width
    if (this.visible) this.visibility()
  }

  #frame() {
    if (!this.cellWidth) return
    const ctx = this.ctx
    const style = getComputedStyle(this.element)
    const dark = style.colorScheme === "dark"
    const still = this.motion.matches
    const time = still ? 9 : (performance.now() - this.started) / 1000 + 9
    const bounds = this.element.getBoundingClientRect()
    const x = this.pointer?.[0] - bounds.left
    const y = this.pointer?.[1] - bounds.top
    ctx.clearRect(0, 0, this.width, this.height)
    ctx.fillStyle = style.color
    ctx.textBaseline = "top"

    for (let row = 0; row < this.height / LINE_HEIGHT; row++) {
      const top = row * LINE_HEIGHT
      const phase = Math.sin(row * 0.21 + time * 0.35) * 0.9
      const q = row * 0.17
      for (let column = 0; column < this.width / this.cellWidth; column++) {
        const left = column * this.cellWidth
        if (this.desktop.matches && left < this.width * 0.44) continue
        const u = column * 0.085 + phase
        const reaction = this.pointer && !still ? Math.max(0, 1 - Math.hypot(left - x, top - y) / POINTER_RADIUS) * 0.42 : 0
        const density = 0.5 + 0.26 * Math.sin(1.3 * u + 0.4 * time) +
          0.16 * Math.sin(1.9 * q - 0.3 * time + 0.7 * u) +
          0.1 * Math.sin(2.3 * (u + q) + 0.55 * time) + reaction
        const strength = Math.max(0, Math.min(1, density))
        const glyph = RAMP[Math.min(RAMP.length - 1, Math.floor(strength * RAMP.length))]
        if (glyph === " ") continue

        ctx.globalAlpha = dark ? 0.12 + 0.06 * strength : 0.21 + 0.21 * strength
        ctx.fillText(glyph, left, top)
      }
    }

    this.canvasTarget.hidden = false
    if (!still) this.timer = setTimeout(() => this.#frame(), FRAME_MS)
  }
}
