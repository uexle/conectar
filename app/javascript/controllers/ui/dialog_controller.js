import { Controller } from "@hotwired/stimulus"

const FOCUSABLE = "a[href], button:not(:disabled), input:not(:disabled):not([type='hidden']), select:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex='-1'])"

// Opens the native <dialog> as a modal: focus trap, Esc and focus return are the browser's. Here:
// the open at load for the catalog, the click on the veil, and the non-dismissible case.
export default class extends Controller {
  static targets = [ "dialog", "body", "trigger" ]
  static values = { open: Boolean, dismissible: { type: Boolean, default: true } }

  connect() {
    if (this.openValue) this.open()
  }

  disconnect() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  // Removing `open` by morph leaves a native modal in the top layer and the page inert.
  // Close it through the browser before morph; reopen only when the server requests it (422).
  beforeMorph(event) {
    if (event.target === this.element && this.dialogTarget.open) this.close()
  }

  afterMorph(event) {
    if (event.target === this.element && this.openValue) this.open()
  }

  open() {
    if (this.dialogTarget.open) return

    this.dialogTarget.showModal()
    this.#expand(true)
    // The browser focuses the first thing in the markup, the close button; the body comes first
    // unless the content asked for a focus of its own with autofocus.
    if (!this.dialogTarget.querySelector("[autofocus]")) this.bodyTarget.querySelector(FOCUSABLE)?.focus()
  }

  close() {
    this.dialogTarget.close()
  }

  // Esc, the veil and close() all end in the dialog's own `close` event.
  closed() {
    this.#expand(this.dialogTarget.open)
  }

  // A click that lands on the dialog itself, not on its content, is a click on the veil.
  backdrop(event) {
    if (this.dismissibleValue && event.target === this.dialogTarget) this.close()
  }

  // Chrome lets a second Esc through the `cancel` event, so the key itself is held back too.
  cancel(event) {
    if (!this.dismissibleValue) event.preventDefault()
  }

  keydown(event) {
    if (event.key === "Escape" && !this.dismissibleValue) event.preventDefault()
  }

  #expand(expanded) {
    if (this.hasTriggerTarget) this.triggerTarget.setAttribute("aria-expanded", expanded)
  }
}
