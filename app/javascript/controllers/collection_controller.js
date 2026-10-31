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

    // Canceling turbo:click only hands the link back to the browser, which would load the whole page
    // over this visit: the click itself has to stop too.
    event.preventDefault()
    event.detail.originalEvent.preventDefault()
    this.#busy()
    Turbo.visit(event.detail.url, { action: "replace" })
  }

  search() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      this.#busy()
      Turbo.visit(this.#searchUrl, { action: "replace" })
    }, 300)
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  // A visit, not a submit: the answer of the search before can land as this one starts, and a form
  // answer cancels the request under way (the page would stay on the older text).
  get #searchUrl() {
    const url = new URL(this.formTarget.action)
    url.search = new URLSearchParams(new FormData(this.formTarget)).toString()
    return url.toString()
  }

  #busy() {
    if (this.hasGridTarget) this.gridTarget.setAttribute("aria-busy", "true")
  }
}
