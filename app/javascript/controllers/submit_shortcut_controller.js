import { Controller } from "@hotwired/stimulus"

// ⌘/Ctrl+Enter submits the form from any field, as in the record panel. With a "continue" box
// (add another) the shortcut checks it first: save and open the form again.
export default class extends Controller {
  static targets = ["continue"]

  submit(event) {
    if (event.key !== "Enter" || !(event.metaKey || event.ctrlKey)) return

    event.preventDefault()
    if (this.hasContinueTarget) this.continueTarget.checked = true
    this.element.requestSubmit()
  }
}
