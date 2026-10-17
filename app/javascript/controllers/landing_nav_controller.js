import { Controller } from "@hotwired/stimulus"
import { ScrollTrigger } from "gsap/ScrollTrigger"

const HOME_IDS = new Set([ "how-it-works", "pricing", "documentation", "demo", "product", "main" ])

// In-page anchors on the portal home. Native hash scroll breaks across the
// how-it-works ScrollTrigger pin, so use its measured document position.
export default class extends Controller {
  #onClick = null
  #onLoad = null
  #rafIds = []

  connect() {
    this.#onClick = (event) => this.#handleClick(event)
    this.#onLoad = () => this.#scrollHash({ instant: true })
    document.addEventListener("click", this.#onClick)
    document.addEventListener("turbo:load", this.#onLoad)
    document.addEventListener("turbo:frame-load", this.#onLoad)
    this.#raf(() => this.#scrollHash({ instant: true }))
  }

  disconnect() {
    document.removeEventListener("click", this.#onClick)
    document.removeEventListener("turbo:load", this.#onLoad)
    document.removeEventListener("turbo:frame-load", this.#onLoad)
    this.#clearScheduled()
  }

  #clearScheduled() {
    this.#rafIds.forEach((id) => cancelAnimationFrame(id))
    this.#rafIds = []
  }

  #raf(fn) {
    const id = requestAnimationFrame(fn)
    this.#rafIds.push(id)
    return id
  }

  #handleClick(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const anchor = event.target.closest("a[href]")
    if (!anchor) return

    let url
    try {
      url = new URL(anchor.href, window.location.origin)
    } catch {
      return
    }

    if (url.origin !== window.location.origin) return
    if (url.pathname !== "/" && url.pathname !== "") return
    if (!url.hash || url.hash === "#") return

    const id = decodeURIComponent(url.hash.slice(1))
    if (!HOME_IDS.has(id)) return

    // Already on home — take over. From another path, let Turbo navigate; turbo:load scrolls.
    if (window.location.pathname !== "/" && window.location.pathname !== "") return

    event.preventDefault()
    this.#scrollToId(id, { instant: false })
  }

  #scrollHash({ instant } = { instant: true }) {
    if (window.location.pathname !== "/" && window.location.pathname !== "") return
    const id = decodeURIComponent(window.location.hash.replace(/^#/, ""))
    if (!id || !HOME_IDS.has(id)) return
    // Wait for Stimulus and the ScrollTrigger pin-spacer before measuring.
    this.#raf(() => {
      this.#raf(() => this.#scrollToId(id, { instant }))
    })
  }

  #scrollToId(id, { instant }) {
    const el = document.getElementById(id)
    if (!el) return

    this.#clearScheduled()
    ScrollTrigger.refresh()

    const top = this.#targetScrollY(id, el)
    const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const behavior = instant || reduceMotion ? "auto" : "smooth"

    window.scrollTo({ top, behavior })
    history.replaceState(null, "", `#${id}`)
    this.#focusTarget(el)
  }

  #focusTarget(el) {
    if (!el.hasAttribute("tabindex")) el.setAttribute("tabindex", "-1")
    try {
      el.focus({ preventScroll: true })
    } catch {
      el.focus()
    }
  }

  // Align the runway with the navbar so the hero status strip scrolls fully behind it.
  #targetScrollY(id, el) {
    if (id === "how-it-works" || id === "demo") {
      const runway = document.getElementById("how-it-works")
      const header = document.querySelector("header.landing-header") || document.querySelector("header")
      if (runway) {
        const top = runway.getBoundingClientRect().top + window.scrollY - (header?.offsetHeight || 56)
        return Math.max(0, Math.round(top))
      }
    }

    const header = document.querySelector("header.landing-header") || document.querySelector("header")
    const offset = (header?.offsetHeight || 56) + (id === "documentation" ? 12 : 0)
    return Math.max(0, Math.round(el.getBoundingClientRect().top + window.scrollY - offset))
  }
}
