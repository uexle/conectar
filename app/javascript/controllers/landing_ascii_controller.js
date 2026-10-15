import { Controller } from "@hotwired/stimulus"

const RAMP = " .:-=+*#%@"
const SPEED = 0.28
const ALPHA_LIGHT = 0.22
const ALPHA_DARK = 0.18

// Silk/noise ASCII field — Asciify-inspired, Canvas 2D, no npm.
export default class extends Controller {
  static targets = [ "root", "canvas" ]

  #raf = null
  #io = null
  #ro = null
  #start = 0
  #lastFrame = 0
  #ptr = { x: 0.5, y: 0.5, active: false }
  #onMove = null
  #onLeave = null
  #onVis = null
  #cols = 0
  #rows = 0
  #cell = 13

  connect() {
    if (!this.hasCanvasTarget) return

    this.#cell = this.#narrow() ? 14 : 12
    this.#resize()
    this.#paint(0)
    this.#watchResize()

    if (this.#reducedMotion() || this.#narrow()) return

    this.#start = performance.now()
    this.#bindPointer()
    this.#watchVisibility()
    this.#watchIntersect()
    this.#loop()
  }

  disconnect() {
    this.#stop()
    this.#unbindPointer()
    this.#io?.disconnect()
    this.#io = null
    this.#ro?.disconnect()
    this.#ro = null
    if (this.#onVis) {
      document.removeEventListener("visibilitychange", this.#onVis)
      this.#onVis = null
    }
  }

  #loop = () => {
    this.#raf = requestAnimationFrame(this.#loop)
    if (document.hidden) return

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
    const canvas = this.canvasTarget
    const ctx = canvas.getContext("2d")
    if (!ctx || !this.#cols || !this.#rows) return

    const dpr = Math.min(window.devicePixelRatio || 1, 2)
    const w = canvas.clientWidth
    const h = canvas.clientHeight
    if (canvas.width !== Math.floor(w * dpr) || canvas.height !== Math.floor(h * dpr)) {
      canvas.width = Math.floor(w * dpr)
      canvas.height = Math.floor(h * dpr)
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
    }

    ctx.clearRect(0, 0, w, h)
    ctx.font = `${this.#cell * 0.92}px ui-monospace, SFMono-Regular, Menlo, Consolas, monospace`
    ctx.textBaseline = "top"

    const ink = this.#ink()
    const alpha = this.#dark() ? ALPHA_DARK : ALPHA_LIGHT
    ctx.fillStyle = ink
    ctx.globalAlpha = alpha

    const time = t * SPEED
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

        if (this.#ptr.active) {
          const dx = u - px
          const dy = v - py
          const fall = Math.exp(-(dx * dx + dy * dy) * 22)
          d += fall * 0.16
        }

        d = Math.max(0, Math.min(1, d))
        // Keep more of the ramp for light-mode contrast; still avoid full @ carpet
        d = 0.12 + d * 0.78
        const ch = RAMP[Math.min(RAMP.length - 1, Math.floor(d * (RAMP.length - 1)))]
        if (ch === " ") continue
        ctx.fillText(ch, x * this.#cell, y * this.#cell)
      }
    }

    ctx.globalAlpha = 1
  }

  #noise(x, y) {
    // Smooth value-ish field (sin stack) — silk, not hash speckles
    const n =
      Math.sin(x * 1.7 + y * 1.1) * 0.5 +
      Math.sin(x * 3.3 - y * 2.1) * 0.28 +
      Math.sin(x * 6.1 + y * 4.4) * 0.14
    return n * 0.5 + 0.5
  }

  #resize() {
    const el = this.hasRootTarget ? this.rootTarget : this.element
    const w = el.clientWidth || 1
    const h = el.clientHeight || 1
    this.#cols = Math.ceil(w / this.#cell)
    this.#rows = Math.ceil(h / this.#cell)
  }

  #watchResize() {
    this.#ro = new ResizeObserver(() => {
      this.#resize()
      if (this.#reducedMotion() || this.#narrow() || !this.#raf) this.#paint(0)
    })
    this.#ro.observe(this.hasRootTarget ? this.rootTarget : this.element)
  }

  #bindPointer() {
    const hero = this.element.closest(".landing-hero") || this.element
    this.#onMove = (event) => {
      const rect = hero.getBoundingClientRect()
      if (!rect.width || !rect.height) return
      this.#ptr.x = (event.clientX - rect.left) / rect.width
      this.#ptr.y = (event.clientY - rect.top) / rect.height
      this.#ptr.active = true
    }
    this.#onLeave = () => { this.#ptr.active = false }
    hero.addEventListener("pointermove", this.#onMove, { passive: true })
    hero.addEventListener("pointerleave", this.#onLeave, { passive: true })
  }

  #unbindPointer() {
    const hero = this.element.closest(".landing-hero") || this.element
    if (this.#onMove) hero.removeEventListener("pointermove", this.#onMove)
    if (this.#onLeave) hero.removeEventListener("pointerleave", this.#onLeave)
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
    return window.matchMedia("(prefers-color-scheme: dark)").matches
  }

  #reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  #narrow() {
    return window.matchMedia("(max-width: 1023px)").matches
  }
}
