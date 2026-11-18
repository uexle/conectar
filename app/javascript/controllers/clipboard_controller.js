import { Controller } from "@hotwired/stimulus"

// Copies `text`. The targets and messages are optional: with them (Ui::CopyField) the icon
// swaps for 2 s and the status region announces the result; without them it only copies. With a
// `failed` target too (Ui::CodePanel), a failure also shows for 2 s on the button.
export default class extends Controller {
  static values = { text: String, copied: String, failed: String }
  static targets = ["idle", "done", "failed", "status"]

  disconnect() {
    clearTimeout(this.timer)
  }

  async copy() {
    if (!this.textValue) return

    try {
      await navigator.clipboard.writeText(this.textValue)
    } catch (error) {
      if (!this.hasStatusTarget) throw error

      this.statusTarget.textContent = this.failedValue
      if (this.hasFailedTarget) this.show(this.failedTarget)
      return
    }

    this.confirm()
  }

  confirm() {
    if (this.hasStatusTarget) this.statusTarget.textContent = this.copiedValue
    if (this.hasIdleTarget && this.hasDoneTarget) this.show(this.doneTarget)
  }

  // Shows one state of the button for 2 s, then the idle one again.
  show(state) {
    this.idleTarget.classList.add("hidden")
    this.doneTarget.classList.add("hidden")
    this.failedTargets.forEach((target) => target.classList.add("hidden"))
    state.classList.remove("hidden")

    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.reset(), 2000)
  }

  reset() {
    if (this.hasIdleTarget && this.hasDoneTarget) {
      this.idleTarget.classList.remove("hidden")
      this.doneTarget.classList.add("hidden")
    }
    this.failedTargets.forEach((target) => target.classList.add("hidden"))
    if (this.hasStatusTarget) this.statusTarget.textContent = ""
  }
}
