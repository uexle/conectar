import { Controller } from "@hotwired/stimulus"

// Data ⇄ Structure cross-fade. Both pages carry `turbo-view-transition`, and Turbo transitions only
// when the page left and the page shown both have it; it is taken out once a page shows and put back
// by a click on the switch, so filters, paging and the morph refreshes of either page don't fade.
export default class extends Controller {
  connect() {
    this.disarm()
  }

  arm(event) {
    const link = event.target.closest("a[href]")
    if (!link || link.getAttribute("aria-current") === "page" || this.#meta) return

    document.head.append(Object.assign(document.createElement("meta"), { name: "turbo-view-transition", content: "true" }))
  }

  disarm() {
    this.#meta?.remove()
  }

  get #meta() {
    return document.head.querySelector("meta[name='turbo-view-transition']")
  }
}
