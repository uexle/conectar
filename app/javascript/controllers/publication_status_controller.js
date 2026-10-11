import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  #tickId = null

  connect() {
    this.#tickId = window.setInterval(() => this.refresh(), 1500)
  }

  disconnect() {
    if (this.#tickId) window.clearInterval(this.#tickId)
  }

  refresh() {
    Turbo.visit(window.location.href, { action: "replace" })
  }
}
