import { Controller } from "@hotwired/stimulus"

// Compact sticky header after the page sentinel leaves the viewport.
export default class extends Controller {
  static targets = [ "sentinel", "bar" ]
  static classes = [ "compact" ]

  #observer = null
  #onPageShow = null

  connect() {
    this.#sync()
    this.#observer = new IntersectionObserver(
      ([ entry ]) => this.#apply(!entry.isIntersecting),
      { threshold: 0 }
    )
    this.#observer.observe(this.sentinelTarget)

    this.#onPageShow = () => this.#sync()
    window.addEventListener("pageshow", this.#onPageShow)
  }

  disconnect() {
    this.#observer?.disconnect()
    this.#observer = null
    window.removeEventListener("pageshow", this.#onPageShow)
  }

  #sync() {
    const rect = this.sentinelTarget.getBoundingClientRect()
    this.#apply(rect.bottom < 0)
  }

  #apply(compact) {
    const className = this.hasCompactClass ? this.compactClasses[0] : "landing-header-compact"
    this.barTarget.classList.toggle(className, compact)
  }
}
