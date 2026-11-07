import { Controller } from "@hotwired/stimulus"

// Searches a list in place: the answer replaces the results. Only the last query counts (an older
// answer arriving late is dropped), the results dim while it runs, and a failure shows "Try again".
export default class extends Controller {
  static targets = [ "query", "frame", "error" ]
  static values = { url: String, debounce: { type: Number, default: 200 } }
  #timer = null
  #request = null

  // Lifecycle
  disconnect() {
    clearTimeout(this.#timer)
    this.#request?.abort()
  }

  // Actions
  search() {
    clearTimeout(this.#timer)
    this.#timer = setTimeout(() => this.#fetch(), this.debounceValue)
  }

  retry() {
    this.#fetch()
  }

  // Private
  async #fetch() {
    if (!this.hasFrameTarget) return

    this.#request?.abort()
    const request = new AbortController()
    this.#request = request
    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("q", this.hasQueryTarget ? this.queryTarget.value : "")
    this.frameTarget.setAttribute("aria-busy", "true")

    try {
      const response = await fetch(url, { headers: { Accept: "text/html" }, credentials: "same-origin", signal: request.signal })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const doc = new DOMParser().parseFromString(await response.text(), "text/html")
      this.frameTarget.replaceChildren(...Array.from(doc.body.children))
    } catch (error) {
      if (error.name === "AbortError") return
      this.#showError()
    } finally {
      if (this.#request === request) {
        this.#request = null
        this.frameTarget.removeAttribute("aria-busy")
      }
    }
  }

  #showError() {
    if (!this.hasErrorTarget) return

    this.frameTarget.replaceChildren(this.errorTarget.content.cloneNode(true))
  }
}
