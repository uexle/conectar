import { Controller } from "@hotwired/stimulus"

// The two moves of the provisioning card (ProvisioningStatus). A new request starts its bar at 0 and
// lets it glide to the first phase. When the refresh that turns the status ready brings the finale
// (the checklist with every phase done), it holds for FINALE_MS before the environment card rises in.
// Without the finale, or with reduced motion, the card shows at once.
const FINALE_MS = 600

export default class extends Controller {
  static values = { intro: Boolean, finale: Boolean }

  #timer = null

  connect() {
    if (this.introValue && !this.#reduced) this.#glideFromZero()
  }

  disconnect() {
    window.clearTimeout(this.#timer)
  }

  finaleValueChanged(finale) {
    if (!finale || this.#reduced) return

    this.element.dataset.finale = "playing"
    this.#timer = window.setTimeout(() => { this.element.dataset.finale = "done" }, FINALE_MS)
  }

  #glideFromZero() {
    const bar = this.element.querySelector("progress[value]")
    if (!bar) return

    const value = bar.value
    bar.value = 0
    requestAnimationFrame(() => requestAnimationFrame(() => { bar.value = value }))
  }

  get #reduced() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
