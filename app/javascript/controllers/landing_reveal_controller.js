import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["window"]

  connect() {
    this.motion = matchMedia("(prefers-reduced-motion: reduce)")
    this.update = () => this.schedule()
    this.motion.addEventListener("change", this.update)
    this.schedule()
  }

  disconnect() {
    this.motion.removeEventListener("change", this.update)
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  schedule() {
    if (this.frame) return

    this.frame = requestAnimationFrame(() => {
      this.frame = null
      const scroll = Math.max(0, scrollY)
      const progress = Math.min(1, scroll / (innerHeight * 0.22))
      if (this.motion.matches || progress === 0 || progress === 1) {
        this.windowTarget.style.insetBlockStart = progress === 1 && !this.motion.matches ? "auto" : ""
        return
      }

      const top = this.element.getBoundingClientRect().top
      const fold = innerHeight * (innerWidth < 1024 ? 0.75 : 0.70)
      const shift = Math.max(0, fold - top - scroll) * (1 - progress) ** 2
      this.windowTarget.style.insetBlockStart = shift ? top + shift + "px" : "auto"
    })
  }
}
