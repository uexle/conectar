import { Controller } from "@hotwired/stimulus"

// Search, filters, sort and pages of a collection are refreshes of the same page: a "replace" visit
// that Turbo morphs (turbo_refreshes_with), so the scroll and the focus in the search stay. A link
// that says its own data-turbo-action (opening a record), or one inside the record panel, is left alone. The grid is busy until the
// new page is in. Only links to this same page; the others visit as usual.
export default class extends Controller {
  static targets = ["form", "grid"]

  replace(event) {
    if (event.target.closest("[data-turbo-action], turbo-frame")) return
    if (new URL(event.detail.url).pathname !== window.location.pathname) return

    event.preventDefault()
    this.#busy()
    Turbo.visit(event.detail.url, { action: "replace" })
  }

  search() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      this.#busy()
      this.formTarget.requestSubmit()
    }, 300)
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  #busy() {
    if (this.hasGridTarget) this.gridTarget.setAttribute("aria-busy", "true")
  }
}
