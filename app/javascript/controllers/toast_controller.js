import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { delay: { type: Number, default: 5000 } }
  #timer = null

  connect() {
    this.#startTimer()
  }

  disconnect() {
    this.#stopTimer()
  }

  dismiss() {
    this.#stopTimer()
    this.element.remove()
  }

  pause() {
    this.#stopTimer()
  }

  resume() {
    this.#startTimer()
  }

  #startTimer() {
    this.#stopTimer()
    const raw = this.delayValue
    const delay = raw >= 1000 ? raw : 5000
    this.#timer = setTimeout(() => this.dismiss(), delay)
  }

  #stopTimer() {
    clearTimeout(this.#timer)
    this.#timer = null
  }
}
