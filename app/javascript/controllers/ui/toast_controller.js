import { Controller } from "@hotwired/stimulus"

// Counts the time of one toast and removes it. The pointer or the focus on it pauses the count; it
// starts again from the full time when both are gone. 0 never dismisses by itself.
export default class extends Controller {
  static values = { duration: { type: Number, default: 5000 } }
  #timer = null
  #holds = 0

  connect() {
    this.#start()
  }

  disconnect() {
    clearTimeout(this.#timer)
  }

  hold() {
    this.#holds += 1
    clearTimeout(this.#timer)
  }

  release() {
    this.#holds = Math.max(0, this.#holds - 1)
    if (this.#holds === 0) this.#start()
  }

  dismiss() {
    clearTimeout(this.#timer)
    this.element.remove()
  }

  // The action is a form: let it be sent first, then take the toast away.
  acted() {
    setTimeout(() => this.dismiss(), 0)
  }

  #start() {
    clearTimeout(this.#timer)
    if (this.durationValue > 0) this.#timer = setTimeout(() => this.dismiss(), this.durationValue)
  }
}
