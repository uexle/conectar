import { Controller } from "@hotwired/stimulus"

// Attach to a form or to its dialog so the footer buttons are in scope too. With a
// "continue" checkbox, ⌘/Ctrl+Enter checks it to save and open the form again.
export default class extends Controller {
  static targets = ["continue", "form"]
  static values = { save: Boolean }

  submit(event) {
    if (event.defaultPrevented || event.isComposing || event.altKey || event.shiftKey || !(event.metaKey || event.ctrlKey)) return

    const enter = event.key === "Enter"
    if (!enter && !(this.saveValue && event.key.toLowerCase() === "s")) return

    const form = this.hasFormTarget ? this.formTarget : this.element
    const submitter = Array.from(form.elements).find((control) => control.type === "submit" && !control.matches(":disabled"))
    event.preventDefault()
    if (event.repeat || !submitter) return

    if (enter && this.hasContinueTarget) this.continueTarget.checked = true
    form.requestSubmit(submitter)
  }
}
