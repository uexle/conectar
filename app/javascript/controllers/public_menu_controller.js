import { Controller } from "@hotwired/stimulus"

// The public navigation's menu below md: a full-sheet modal dialog. Esc closes it natively; any
// close puts aria-expanded back and the focus on the menu button. Closed before Turbo caches the
// page, so Back never shows it open. A theme or language change morphs the page in place: the open
// sheet and its button keep their state.
export default class extends Controller {
  static targets = [ "button", "sheet" ]

  open() {
    if (this.sheetTarget.open) return

    this.sheetTarget.showModal()
    this.buttonTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    if (this.sheetTarget.open) this.sheetTarget.close()
  }

  follow(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    this.following = true
    this.close()
  }

  keep(event) {
    const { target, detail: { attributeName } } = event
    if ((target === this.sheetTarget && attributeName === "open") || (target === this.buttonTarget && attributeName === "aria-expanded")) {
      event.preventDefault()
    }
  }

  closed() {
    this.buttonTarget.setAttribute("aria-expanded", "false")
    if (!this.following && this.buttonTarget.checkVisibility()) this.buttonTarget.focus({ preventScroll: true })
    this.following = false
  }
}
