import { Controller } from "@hotwired/stimulus"
import { ScrollTrigger } from "gsap/ScrollTrigger"

const HOME_IDS = new Set([ "how-it-works", "pricing", "documentation", "demo", "product", "main" ])

// In-page anchors on the portal home. Native hash scroll breaks across the
// how-it-works ScrollTrigger pin — jump to the measured document Y instead.
export default class extends Controller {
  #onClick = null
  #onLoad = null

  connect() {
    this.#onClick = (event) => this.#handleClick(event)
    this.#onLoad = () => this.#scrollHash({ instant: true })
    document.addEventListener("click", this.#onClick)
    document.addEventListener("turbo:load", this.#onLoad)
    document.addEventListener("turbo:frame-load", this.#onLoad)
    requestAnimationFrame(() => this.#scrollHash({ instant: true }))
  }

  disconnect() {
    document.removeEventListener("click", this.#onClick)
    document.removeEventListener("turbo:load", this.#onLoad)
    document.removeEventListener("turbo:frame-load", this.#onLoad)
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
    // Instant jump past the how-it-works pin — smooth scroll drifts while pinned.
    const pastPin = id === "pricing" || id === "documentation"
    this.#scrollToId(id, { instant: pastPin })
  }

  #scrollHash({ instant } = { instant: true }) {
    if (window.location.pathname !== "/" && window.location.pathname !== "") return
    const id = decodeURIComponent(window.location.hash.replace(/^#/, ""))
    if (!id || !HOME_IDS.has(id)) return
    // Wait a frame so ScrollTrigger pin-spacer exists before measuring
    requestAnimationFrame(() => {
      requestAnimationFrame(() => this.#scrollToId(id, { instant }))
    })
  }

  #scrollToId(id, { instant }) {
    const el = document.getElementById(id)
    if (!el) return

    ScrollTrigger.refresh()

    const header = document.querySelector("header")
    const offset = (header?.offsetHeight || 56) + 16
    const top = Math.max(0, Math.round(el.getBoundingClientRect().top + window.scrollY - offset))

    window.scrollTo({ top, behavior: instant ? "auto" : "smooth" })
    history.replaceState(null, "", `#${id}`)

    // Smooth scroll through a pin drifts; settle once after the jump/animation.
    if (instant) {
      ScrollTrigger.update()
    } else {
      window.setTimeout(() => {
        ScrollTrigger.refresh()
        const settled = Math.max(0, Math.round(el.getBoundingClientRect().top + window.scrollY - offset))
        if (Math.abs(window.scrollY - settled) > 4) {
          window.scrollTo({ top: settled, behavior: "auto" })
        }
        ScrollTrigger.update()
      }, 450)
    }
  }
}
