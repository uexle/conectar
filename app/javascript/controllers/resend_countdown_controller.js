import { Controller } from "@hotwired/stimulus"

// The resend button of the code screen. The server says how many seconds of the cooldown are left
// (from when this browser last got a code), so a reload does not restart the count. Until then the
// button is disabled and reads "Resend in m:ss"; at zero it is the plain button again. Without JS
// the button stays enabled and the server answers a too-early resend as before.
export default class extends Controller {
  static targets = ["label"]
  static values = { seconds: Number, waiting: String, ready: String }

  connect() {
    this.endsAt = Date.now() + this.secondsValue * 1000
    this.tick()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  tick() {
    const left = Math.ceil((this.endsAt - Date.now()) / 1000)
    if (left <= 0) {
      this.element.disabled = false
      this.labelTarget.textContent = this.readyValue
      return
    }

    this.element.disabled = true
    const minutes = Math.floor(left / 60)
    const seconds = String(left % 60).padStart(2, "0")
    this.labelTarget.textContent = this.waitingValue.replace("%{time}", `${minutes}:${seconds}`)
    this.timer = setTimeout(() => this.tick(), 1000)
  }
}
