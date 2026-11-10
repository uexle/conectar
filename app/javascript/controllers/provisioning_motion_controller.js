import { Controller } from "@hotwired/stimulus"

// The end of the provisioning card (ProvisioningStatus). Each other step glides on its own: the
// refresh morphs the bar's value and the fill eases (Ui::Progress).
// When the refresh that turns the status ready brings the finale (the checklist with every phase
// done), it closes in beats: `closing` shows the phase that ran done and the bar at its percent;
// CLOSING_MS later `playing` checks the ready phase and fills the bar; FINALE_MS later `done` lets
// the environment card rise in.
// Without the finale, or with reduced motion, the card shows at once.
const CLOSING_MS = 250
const FINALE_MS = 600

export default class extends Controller {
  static values = { finale: Boolean, closing: Number, closingLabel: String }

  #timers = []

  disconnect() {
    this.#timers.forEach((timer) => window.clearTimeout(timer))
    this.#timers = []
  }

  finaleValueChanged(finale) {
    if (!finale || this.#reduced) return

    const full = this.#bar?.value
    const ready = this.#part("label")?.textContent
    this.#beat("closing", () => this.#show(this.closingValue, this.closingLabelValue))
    this.#later(CLOSING_MS, () => this.#beat("playing", () => this.#show(full, ready)))
    this.#later(CLOSING_MS + FINALE_MS, () => this.#beat("done"))
  }

  // The bar, its number and (when given) its label move together.
  #show(value, label) {
    const bar = this.#bar
    if (!bar || value === undefined) return

    bar.value = value
    const number = this.#part("value")
    if (number) number.textContent = `${value}%`
    const name = this.#part("label")
    if (name && label) name.textContent = label
  }

  #part(name) {
    return this.element.querySelector(`[data-progress-part=${name}]`)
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
