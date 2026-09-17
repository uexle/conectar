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
    const stack = this.element.parentElement
    this.element.remove()
    if (stack && stack.children.length === 0) stack.remove()
  }

  pause() {
    this.#stopTimer()
  }

  resume() {
    this.#startTimer()
  }

  #startTimer() {
    this.#stopTimer()
    this.#timer = setTimeout(() => this.dismiss(), this.delayValue)
  }

  #stopTimer() {
    clearTimeout(this.#timer)
    this.#timer = null
  }
}
