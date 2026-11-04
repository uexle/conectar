import { Controller } from "@hotwired/stimulus"
import { cable } from "@hotwired/turbo-rails"

const HEARTBEAT = 30_000

// Presence in a records grid: subscribes while the grid is open, beats every 30 s and reloads its own
// stack (the server's GET, in the viewer's scope) when someone arrives or leaves.
export default class extends Controller {
  static values = { model: Number, url: String }

  async connect() {
    this.connected = true
    const subscription = await cable.subscribeTo(
      { channel: "RecordsPresenceChannel", model: this.modelValue },
      { received: () => this.reload() }
    )
    // Left before the consumer was ready: drop the subscription instead of leaking it.
    if (!this.connected) return subscription.unsubscribe()

    this.subscription = subscription
    this.timer = setInterval(() => {
      this.subscription?.perform("appear")
      this.reload()
    }, HEARTBEAT)
  }

  disconnect() {
    this.connected = false
    clearInterval(this.timer)
    this.subscription?.unsubscribe()
    this.subscription = null
  }

  reload() {
    if (this.element.src) {
      this.element.reload()
    } else {
      this.element.src = this.urlValue
    }
  }
}
