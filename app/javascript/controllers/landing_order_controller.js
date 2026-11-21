import { Controller } from "@hotwired/stimulus"

const DEMO = ["em_aberto", "pago", "enviado", "entregue"]
const INTERVAL = 3200

export default class extends Controller {
  static targets = ["demo", "trigger", "dot", "label", "option", "cell", "connector", "line", "value", "updatedAt"]

  connect() {
    this.status ??= JSON.parse(this.valueTarget.textContent)
    this.updatedAt ??= JSON.parse(this.updatedAtTarget.textContent)
    this.motion = matchMedia("(prefers-reduced-motion: reduce)")
    this.motionChanged = () => this.refresh()
    this.motion.addEventListener("change", this.motionChanged)
    this.observer = new IntersectionObserver(([entry]) => {
      this.visible = entry.isIntersecting && entry.intersectionRatio >= 0.3
      this.schedule()
    }, { threshold: 0.3 })
    this.observer.observe(this.demoTarget)
    this.refresh()
  }

  disconnect() {
    this.motion.removeEventListener("change", this.motionChanged)
    this.observer.disconnect()
    clearTimeout(this.timer)
    this.animations?.forEach((animation) => animation.cancel())
  }

  refresh() {
    this.triggerTarget.disabled = false
    this.#render()
    this.schedule()
  }

  schedule() {
    clearTimeout(this.timer)
    if (this.paused || !this.visible || document.hidden || this.motion.matches) return

    this.timer = setTimeout(() => {
      const next = (DEMO.indexOf(this.status) + 1) % DEMO.length
      this.#select(DEMO[next])
      this.schedule()
    }, INTERVAL)
  }

  pause() {
    this.paused = true
    clearTimeout(this.timer)
  }

  change(event) {
    this.pause()
    this.#select(event.currentTarget.dataset.status)
  }

  #render() {
    const options = this.optionTargets
    const option = options.find((item) => item.dataset.status === this.status)
    if (!option) return

    for (const item of options) {
      item.setAttribute("aria-current", item === option)
      this.dotTarget.classList.remove(item.dataset.tone)
    }
    this.dotTarget.classList.add(option.dataset.tone)
    this.labelTarget.textContent = option.textContent.trim()
    this.valueTarget.textContent = JSON.stringify(this.status)
    this.updatedAtTarget.textContent = JSON.stringify(this.updatedAt)
  }

  #select(status) {
    if (this.status === status) return

    this.status = status
    this.updatedAt = new Date().toISOString().replace(/\.\d{3}Z$/, "Z")
    this.#render()
    this.animations?.forEach((animation) => animation.cancel())
    if (this.motion.matches) return

    const tint = "color-mix(in srgb, var(--ui-brand) 44%, transparent)"
    const pulse = [{ backgroundColor: tint, offset: 0 }]
    const timing = { duration: 900, easing: "ease-out" }
    this.animations = [
      this.cellTarget.animate(pulse, timing),
      this.connectorTarget.animate([{ color: "var(--ui-accent)", offset: 0 }], { ...timing, delay: 110 }),
      this.lineTarget.animate(pulse, { ...timing, delay: 190 })
    ]
  }
}
