import { Controller } from "@hotwired/stimulus"
import { afterPageTransition } from "page_transitions"

// The two moves of the provisioning card (ProvisioningStatus).
// - A new request starts its bar at 0 and, once the page swap is over (so the move is seen whole),
//   lets it glide to the queue's percent.
// - When the refresh that turns the status ready brings the finale (the checklist with every phase
//   done), it closes in beats: `closing` shows the phase that ran done and the bar at its percent;
//   CLOSING_MS later `playing` checks the ready phase and fills the bar; FINALE_MS later `done`
//   lets the environment card rise in.
// Without the finale, or with reduced motion, the card shows at once.
const CLOSING_MS = 250
const FINALE_MS = 600

export default class extends Controller {
  static values = { intro: Boolean, finale: Boolean, closing: Number }

  #timers = []

  connect() {
    if (this.introValue && !this.#reduced) this.#glideFromZero()
  }

  disconnect() {
    this.#timers.forEach((timer) => window.clearTimeout(timer))
    this.#timers = []
  }

  finaleValueChanged(finale) {
    if (!finale || this.#reduced) return

    const bar = this.#bar
    const full = bar?.value
    this.#beat("closing", () => { if (bar) bar.value = this.closingValue })
    this.#later(CLOSING_MS, () => this.#beat("playing", () => { if (bar) bar.value = full }))
    this.#later(CLOSING_MS + FINALE_MS, () => this.#beat("done"))
  }

  #glideFromZero() {
    const bar = this.#bar
    if (!bar) return

    const value = bar.value
    bar.value = 0
    afterPageTransition().then(() => requestAnimationFrame(() => requestAnimationFrame(() => { bar.value = value })))
  }

  #beat(name, change = () => {}) {
    this.element.dataset.finale = name
    change()
  }

  #later(ms, callback) {
    this.#timers.push(window.setTimeout(callback, ms))
  }

  get #bar() {
    return this.element.querySelector("progress[value]")
  }

  get #reduced() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
