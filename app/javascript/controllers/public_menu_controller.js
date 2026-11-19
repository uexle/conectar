import { Controller } from "@hotwired/stimulus"

// The public navigation's menu below md: a full-sheet modal dialog. Esc closes it natively; any
// close puts aria-expanded back and the focus on the menu button. Closed before Turbo caches the
// page, so Back never shows it open.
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

  closed() {
    this.buttonTarget.setAttribute("aria-expanded", "false")
    if (this.buttonTarget.checkVisibility()) this.buttonTarget.focus()
  }
}
