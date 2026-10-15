import { Controller } from "@hotwired/stimulus"

// One-shot enter reveals. Persist .is-revealed on the DOM for Turbo cache.
export default class extends Controller {
  static targets = [ "item" ]
  static classes = [ "visible" ]
  static values = {
    once: { type: Boolean, default: true },
    threshold: { type: Number, default: 0.15 },
    rootMargin: { type: String, default: "0px 0px -8% 0px" }
  }

  #observer = null

  connect() {
    if (this.#reducedMotion()) {
      this.#revealAll()
      return
    }

    this.#observer = new IntersectionObserver(
      (entries) => this.#onIntersect(entries),
      { threshold: this.thresholdValue, rootMargin: this.rootMarginValue }
    )

    this.#elements().forEach((el) => {
      if (el.classList.contains(this.#visibleClass())) return

      if (this.#alreadyVisible(el)) {
        el.classList.add(this.#visibleClass())
        return
      }

      // Hide only when motion is allowed and the element is still off-screen.
      el.classList.add("landing-reveal")
      this.#observer.observe(el)
    })
  }

  disconnect() {
    this.#observer?.disconnect()
    this.#observer = null
  }

  #onIntersect(entries) {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return

      entry.target.classList.add(this.#visibleClass())
      if (this.onceValue) this.#observer.unobserve(entry.target)
    })
  }

  #alreadyVisible(el) {
    const rect = el.getBoundingClientRect()
    const vh = window.innerHeight || document.documentElement.clientHeight
    return rect.top < vh * 0.92 && rect.bottom > 0
  }

  #revealAll() {
    this.#elements().forEach((el) => el.classList.add(this.#visibleClass()))
  }

  #elements() {
    return this.hasItemTarget ? this.itemTargets : [ this.element ]
  }

  #visibleClass() {
    return this.hasVisibleClass ? this.visibleClass : "is-revealed"
  }

  #reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
