import { Controller } from "@hotwired/stimulus"

// The browser opens, closes and places the panel (popover + anchor positioning). This names the
// anchor (set through the CSSOM: the CSP drops an inline style="" attribute), keeps the trigger's
// aria-expanded in step and shows the panel at load when `open` is set (the catalog).
export default class extends Controller {
  static targets = [ "panel" ]
  static values = { open: Boolean, anchor: String }

  connect() {
    if (this.anchorValue) {
      this.element.style.setProperty("anchor-name", this.anchorValue)
      this.panelTarget.style.setProperty("position-anchor", this.anchorValue)
    }
    if (this.openValue && !this.panelTarget.matches(":popover-open")) this.panelTarget.showPopover()
  }

  sync(event) {
    this.#trigger?.setAttribute("aria-expanded", String(event.newState === "open"))
  }

  get #trigger() {
    return this.element.querySelector(`[popovertarget="${this.panelTarget.id}"]`)
  }
}
