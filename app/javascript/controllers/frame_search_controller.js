import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "query", "frame" ]
  static values = { url: String, debounce: { type: Number, default: 200 } }
  #timer = null

  // Lifecycle
  disconnect() {
    clearTimeout(this.#timer)
  }

  // Actions
  search() {
    clearTimeout(this.#timer)
    this.#timer = setTimeout(() => this.#fetch(), this.debounceValue)
  }

  // Private
  async #fetch() {
    if (!this.hasFrameTarget) return

    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("q", this.hasQueryTarget ? this.queryTarget.value : "")
    const response = await fetch(url, { headers: { Accept: "text/html" }, credentials: "same-origin" })
    if (!response.ok) return

    const doc = new DOMParser().parseFromString(await response.text(), "text/html")
    this.frameTarget.replaceChildren(...Array.from(doc.body.children))
  }
}
