import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "clock" ]
  static values = { retryAt: Number }

  #tickId = null
  #refreshing = false

  connect() {
    this.tick()
    this.#tickId = window.setInterval(() => this.tick(), 1000)
  }

  disconnect() {
    if (this.#tickId) window.clearInterval(this.#tickId)
  }

  tick() {
    const remaining = this.retryAtValue - Date.now()
    if (remaining <= 0) {
      if (this.#tickId) window.clearInterval(this.#tickId)
      this.#setClock(0)
      this.#refresh()
      return
    }

    this.#setClock(Math.ceil(remaining / 1000))
  }

  #refresh() {
    if (this.#refreshing) return
    this.#refreshing = true
    Turbo.visit(window.location.href, { action: "replace" })
  }

  #setClock(total) {
    if (!this.hasClockTarget) return

    const hours = Math.floor(total / 3600)
    const minutes = Math.floor((total % 3600) / 60)
    const seconds = total % 60
    this.clockTarget.textContent = [ hours, minutes, seconds ]
      .map((value) => String(value).padStart(2, "0"))
      .join(":")
  }
}
