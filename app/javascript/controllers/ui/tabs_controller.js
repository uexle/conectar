import { Controller } from "@hotwired/stimulus"

// The tabs stay links that work without JS; this only brings the current tab into view when the row
// scrolls sideways (a narrow screen, a long label), moving the row and never the page.
export default class extends Controller {
  connect() {
    const current = this.element.querySelector("[aria-current=page]")
    if (!current) return

    const row = this.element.getBoundingClientRect()
    const tab = current.getBoundingClientRect()
    if (tab.right > row.right) this.element.scrollLeft += tab.right - row.right + 16
    else if (tab.left < row.left) this.element.scrollLeft -= row.left - tab.left + 16
  }
}
