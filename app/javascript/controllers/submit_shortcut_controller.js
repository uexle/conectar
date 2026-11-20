import { Controller } from "@hotwired/stimulus"

// ⌘/Ctrl+Enter submits the form from any field, as in the record panel. With a "continue" box
// (add another) the shortcut checks it first: save and open the form again.
export default class extends Controller {
  static targets = ["continue"]
  static values = { save: Boolean }

  submit(event) {
    if (event.defaultPrevented || event.isComposing || event.altKey || event.shiftKey || !(event.metaKey || event.ctrlKey)) return

    const enter = event.key === "Enter"
    if (!enter && !(this.saveValue && event.key.toLowerCase() === "s")) return

    const submitter = Array.from(this.element.elements).find((control) => control.type === "submit" && !control.matches(":disabled"))
    event.preventDefault()
    if (event.repeat || !submitter) return

    if (enter && this.hasContinueTarget) this.continueTarget.checked = true
    this.element.requestSubmit(submitter)
  }
}
