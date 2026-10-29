import { Controller } from "@hotwired/stimulus"

// The browser opens, closes and places the panel (popover + anchor positioning). This names the
// anchor (set through the CSSOM: the CSP drops an inline style="" attribute), keeps the trigger's
// aria-expanded in step and shows the panel at load when `open` is set (the catalog), or when a
// morph sets it on a popover already there (a publication that fails while the page is open). A
// morph drops the anchor (it is no attribute of the page): it is named again after one.
export default class extends Controller {
  static targets = [ "panel" ]
  static values = { open: Boolean, anchor: String }

  connect() {
    this.anchor = this.anchor.bind(this)
    document.addEventListener("turbo:morph", this.anchor)
    this.openValueChanged()
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.anchor)
  }

  openValueChanged() {
    if (!this.hasPanelTarget) return

    this.anchor()
    if (this.openValue && !this.panelTarget.matches(":popover-open")) this.panelTarget.showPopover()
  }

  anchor() {
    if (!this.anchorValue || !this.hasPanelTarget) return

    this.element.style.setProperty("anchor-name", this.anchorValue)
    this.panelTarget.style.setProperty("position-anchor", this.anchorValue)
  }

  sync(event) {
    this.#trigger?.setAttribute("aria-expanded", String(event.newState === "open"))
  }

  get #trigger() {
    return this.element.querySelector(`[popovertarget="${this.panelTarget.id}"]`)
  }
}
