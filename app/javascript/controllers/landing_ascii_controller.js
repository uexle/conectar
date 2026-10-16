import { Controller } from "@hotwired/stimulus"

const DEFAULT_SILK_RAMP = " .:-=+*#%@"
// Middle dot + bullet + white circle — widely available in UI monospace stacks
const DEFAULT_DOTS_RAMP = " ·•○"
const DEFAULT_SPEED = 0.28
// style.md Hero silk Ink ~12–16%; pricing overrides via data values (~0.08–0.09)
const DEFAULT_ALPHA_LIGHT = 0.14
const DEFAULT_ALPHA_DARK = 0.12

// Silk/noise ASCII field — Asciify-inspired, Canvas 2D, no npm.
// Modes: silk (hero) | dots (pricing circular flicker mesh).
export default class extends Controller {
  static targets = [ "root", "canvas" ]
  static values = {
    mode: { type: String, default: "silk" },
    ramp: { type: String, default: "" },
    speed: { type: Number, default: DEFAULT_SPEED },
    alphaLight: { type: Number, default: DEFAULT_ALPHA_LIGHT },
    alphaDark: { type: Number, default: DEFAULT_ALPHA_DARK },
    interactive: { type: Boolean, default: true },
    cell: { type: Number, default: 0 }
  }

  #raf = null
  #io = null
  #ro = null
  #start = 0
  #lastFrame = 0
  #ptr = { x: 0.5, y: 0.5, active: false }
  #onMove = null
  #onLeave = null
  #onVis = null
  #mqNarrow = null
  #mqMotion = null
  #onMq = null
  #cols = 0
  #rows = 0
  #cell = 13
  #host = null

  connect() {
    if (!this.hasCanvasTarget) return

    this.#host = this.hasRootTarget ? this.rootTarget : this.element
    this.#cell = this.#resolveCell()
    this.#resize()
    this.#paint(0)
    this.#watchResize()
    this.#bindMedia()

    if (this.#reducedMotion() || this.#narrow()) return

    this.#armMotion()
  }

  disconnect() {
    this.teardown()
  }

  // Public for turbo:before-cache (application.js)
  teardown() {
    this.#stop()
    this.#unbindPointer()
    this.#unbindMedia()
    this.#io?.disconnect()
    this.#io = null
    this.#ro?.disconnect()
    this.#ro = null
    if (this.#onVis) {
      document.removeEventListener("visibilitychange", this.#onVis)
      this.#onVis = null
    }
    this.#host = null
  }

  #armMotion() {
    if (this.#raf || this.#reducedMotion() || this.#narrow()) return
    this.#start = performance.now()
    if (this.interactiveValue && !this.#onMove) this.#bindPointer()
    if (!this.#onVis) this.#watchVisibility()
    if (!this.#io) this.#watchIntersect()
    this.#loop()
  }

  #freezeMotion() {
    this.#stop()
    this.#paint(0)
  }

  #loop = () => {
    this.#raf = requestAnimationFrame(this.#loop)
    if (document.hidden) return
    if (this.#reducedMotion() || this.#narrow()) {
      this.#freezeMotion()
      return
    }

    const now = performance.now()
    if (now - this.#lastFrame < 33) return // ~30 fps
    this.#lastFrame = now

    const t = (now - this.#start) / 1000
    this.#paint(t)
  }

  #stop() {
    if (this.#raf) cancelAnimationFrame(this.#raf)
    this.#raf = null
  }

  #paint(t) {
    if (this.#dots()) {
      this.#paintDots(t)
    } else {
      this.#paintSilk(t)
    }
  }

  #paintSilk(t) {
    const ctx = this.#prepareCanvas()
    if (!ctx) return

    const ink = this.#ink()
    const alpha = this.#dark() ? this.alphaDarkValue : this.alphaLightValue
    const ramp = this.#ramp()
    ctx.fillStyle = ink
    ctx.globalAlpha = alpha

    const time = t * this.speedValue
    const px = this.#ptr.x
    const py = this.#ptr.y

    for (let y = 0; y < this.#rows; y++) {
      for (let x = 0; x < this.#cols; x++) {
        const u = x / this.#cols
        const v = y / this.#rows
        let d =
          this.#noise(u * 1.8 + time * 0.28, v * 1.6 - time * 0.2) * 0.5 +
          this.#noise(u * 3.6 - time * 0.14, v * 3.2 + time * 0.12) * 0.25 +
          Math.sin((u * 1.4 + v) * 4.2 + time * 0.9) * 0.06 +
          0.42

        if (this.interactiveValue && this.#ptr.active) {
          const dx = u - px
          const dy = v - py
          const fall = Math.exp(-(dx * dx + dy * dy) * 22)
          d += fall * 0.16
        }

        d = Math.max(0, Math.min(1, d))
        d = 0.12 + d * 0.78
        const ch = ramp[Math.min(ramp.length - 1, Math.floor(d * (ramp.length - 1)))]
        if (ch === " ") continue
        ctx.fillText(ch, x * this.#cell, y * this.#cell)
      }
    }

    ctx.globalAlpha = 1
  }

  // Sparse circular field — silk-like flow, mouse bloom, low fill (pricing).
  #paintDots(t) {
    const ctx = this.#prepareCanvas()
    if (!ctx) return

    const ink = this.#ink()
    const baseAlpha = this.#dark() ? this.alphaDarkValue : this.alphaLightValue
    const glyphs = [ ...this.#ramp() ].filter((ch) => ch !== " ")
    if (!glyphs.length) return
    const time = t * this.speedValue
    const px = this.#ptr.x
    const py = this.#ptr.y

    ctx.textAlign = "center"
    ctx.textBaseline = "middle"

    for (let y = 0; y < this.#rows; y++) {
      for (let x = 0; x < this.#cols; x++) {
        const u = x / this.#cols
        const v = y / this.#rows

        // Same silk family as the hero — slower, lower amplitude
        let d =
          this.#noise(u * 1.5 + time * 0.22, v * 1.35 - time * 0.16) * 0.48 +
          this.#noise(u * 3.1 - time * 0.11, v * 2.8 + time * 0.1) * 0.22 +
          Math.sin((u * 1.2 + v) * 3.4 + time * 0.7) * 0.05 +
          0.28

        if (this.interactiveValue && this.#ptr.active) {
          const dx = u - px
          const dy = v - py
          const fall = Math.exp(-(dx * dx + dy * dy) * 18)
          d += fall * 0.28
        }

        d = Math.max(0, Math.min(1, d))

        // High skip → airy mesh (only the brighter silk ridges remain)
        if (d < 0.52) continue

        const tNorm = (d - 0.52) / 0.48
        const idx = Math.min(glyphs.length - 1, Math.floor(tNorm * glyphs.length))
        const ch = glyphs[idx]
        const cellAlpha = baseAlpha * (0.35 + tNorm * 0.65)
        ctx.globalAlpha = cellAlpha
        ctx.fillStyle = ink
        ctx.fillText(ch, x * this.#cell + this.#cell * 0.5, y * this.#cell + this.#cell * 0.5)
      }
    }

    ctx.globalAlpha = 1
    ctx.textAlign = "start"
    ctx.textBaseline = "top"
  }

  #prepareCanvas() {
    const canvas = this.canvasTarget
    const ctx = canvas.getContext("2d")
    if (!ctx || !this.#cols || !this.#rows) return null

    const dpr = Math.min(window.devicePixelRatio || 1, 2)
    const { w, h } = this.#size()
    if (canvas.width !== Math.floor(w * dpr) || canvas.height !== Math.floor(h * dpr)) {
      canvas.width = Math.floor(w * dpr)
      canvas.height = Math.floor(h * dpr)
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
    }

    ctx.clearRect(0, 0, w, h)
    ctx.font = `${this.#cell * (this.#dots() ? 0.72 : 0.92)}px ui-monospace, SFMono-Regular, Menlo, Consolas, monospace`
    ctx.textBaseline = "top"
    ctx.textAlign = "start"
    return ctx
  }

  #size() {
    const canvas = this.canvasTarget
    return { w: canvas.clientWidth, h: canvas.clientHeight }
  }

  #noise(x, y) {
    const n =
      Math.sin(x * 1.7 + y * 1.1) * 0.5 +
      Math.sin(x * 3.3 - y * 2.1) * 0.28 +
      Math.sin(x * 6.1 + y * 4.4) * 0.14
    return n * 0.5 + 0.5
  }

  #ramp() {
    if (this.rampValue) return this.rampValue
    return this.#dots() ? DEFAULT_DOTS_RAMP : DEFAULT_SILK_RAMP
  }

  #dots() {
    return this.modeValue === "dots"
  }

  #resolveCell() {
    if (this.cellValue > 0) return this.cellValue
    if (this.#dots()) return this.#narrow() ? 22 : 20
    return this.#narrow() ? 14 : 12
  }

  #resize() {
    const el = this.#host || this.element
    const w = el.clientWidth || 1
    const h = el.clientHeight || 1
    this.#cols = Math.ceil(w / this.#cell)
    this.#rows = Math.ceil(h / this.#cell)
  }

  #watchResize() {
    this.#ro = new ResizeObserver(() => {
      this.#cell = this.#resolveCell()
      this.#resize()
      if (this.#reducedMotion() || this.#narrow()) {
        this.#freezeMotion()
      } else if (!this.#raf) {
        this.#armMotion()
      } else {
        this.#paint(0)
      }
    })
    this.#ro.observe(this.#host || this.element)
  }

  #bindMedia() {
    this.#mqNarrow = window.matchMedia("(max-width: 1023px)")
    this.#mqMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
    this.#onMq = () => {
      if (this.#reducedMotion() || this.#narrow()) this.#freezeMotion()
      else this.#armMotion()
    }
    this.#mqNarrow.addEventListener?.("change", this.#onMq)
    this.#mqMotion.addEventListener?.("change", this.#onMq)
  }

  #unbindMedia() {
    if (this.#onMq) {
      this.#mqNarrow?.removeEventListener?.("change", this.#onMq)
      this.#mqMotion?.removeEventListener?.("change", this.#onMq)
    }
    this.#onMq = null
    this.#mqNarrow = null
    this.#mqMotion = null
  }

  #pointerHost() {
    return (
      this.element.closest(".landing-hero") ||
      this.element.closest(".landing-pricing-band") ||
      this.#host ||
      this.element
    )
  }

  #bindPointer() {
    const host = this.#pointerHost()
    this.#onMove = (event) => {
      const rect = host.getBoundingClientRect()
      if (!rect.width || !rect.height) return
      this.#ptr.x = (event.clientX - rect.left) / rect.width
      this.#ptr.y = (event.clientY - rect.top) / rect.height
      this.#ptr.active = true
    }
    this.#onLeave = () => { this.#ptr.active = false }
    host.addEventListener("pointermove", this.#onMove, { passive: true })
    host.addEventListener("pointerleave", this.#onLeave, { passive: true })
  }

  #unbindPointer() {
    const host = this.#pointerHost()
    if (this.#onMove) host.removeEventListener("pointermove", this.#onMove)
    if (this.#onLeave) host.removeEventListener("pointerleave", this.#onLeave)
    this.#onMove = null
    this.#onLeave = null
  }

  #watchIntersect() {
    this.#io = new IntersectionObserver(
      ([ entry ]) => {
        if (entry.isIntersecting) {
          if (!this.#raf && !this.#reducedMotion() && !this.#narrow()) {
            this.#start = performance.now()
            this.#loop()
          }
        } else {
          this.#stop()
        }
      },
      { threshold: 0.02 }
    )
    this.#io.observe(this.element)
  }

  #watchVisibility() {
    this.#onVis = () => {
      if (document.hidden) return
      this.#resize()
    }
    document.addEventListener("visibilitychange", this.#onVis)
  }

  #ink() {
    const sample = getComputedStyle(document.documentElement).getPropertyValue("--color-base-content").trim()
    return sample || "#202120"
  }

  #dark() {
    const theme = document.documentElement.getAttribute("data-theme")
    if (theme === "conectar-dark") return true
    if (theme === "conectar") return false
    return window.matchMedia("(prefers-color-scheme: dark)").matches
  }

  #reducedMotion() {
    return this.#mqMotion?.matches ?? window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  #narrow() {
    return this.#mqNarrow?.matches ?? window.matchMedia("(max-width: 1023px)").matches
  }
}
