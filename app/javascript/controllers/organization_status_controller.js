import { Controller } from "@hotwired/stimulus"

// The wait before a new attempt, in whole minutes rounded up ("Available in 42 min"); when it runs
// out the page reloads itself so the button turns on.
export default class extends Controller {
  static targets = [ "remaining" ]
  static values = { retryAt: Number, template: String }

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
      this.#refresh()
      return
    }

    if (this.hasRemainingTarget) {
      this.remainingTarget.textContent = this.templateValue.replace("%{minutes}", Math.ceil(remaining / 60000))
    }
  }

  #refresh() {
    if (this.#refreshing) return
    this.#refreshing = true
    Turbo.visit(window.location.href, { action: "replace" })
  }
}
