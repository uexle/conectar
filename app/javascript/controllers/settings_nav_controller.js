import { Controller } from "@hotwired/stimulus"

// The side navigation of a settings page. A link scrolls to its section inside the page's own scroll
// (this element), and the section under the top third of the view marks its link as it scrolls.
export default class extends Controller {
  static targets = ["link"]

  // A click keeps its link marked while the smooth scroll runs, even if the section cannot reach the top.
  static CLICK_HOLD = 1000

  #held = null

  connect() {
    this.sync()
  }

  disconnect() {
    clearTimeout(this.#held)
  }

  go(event) {
    const link = event.currentTarget
    const section = this.#section(link)
    if (!section) return

    event.preventDefault()
    this.#mark(link)
    clearTimeout(this.#held)
    this.#held = setTimeout(() => { this.#held = null }, this.constructor.CLICK_HOLD)

    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    section.scrollIntoView({ behavior: reduce ? "auto" : "smooth", block: "start" })
    section.tabIndex = -1
    section.focus({ preventScroll: true })
    history.replaceState(history.state, "", link.hash)
  }

  sync() {
    if (this.#held || !this.hasLinkTarget) return

    const { scrollTop, scrollHeight, clientHeight } = this.element
    const line = this.element.getBoundingClientRect().top + clientHeight / 3
    const atEnd = scrollTop + clientHeight >= scrollHeight - 1
    const links = this.linkTargets
    const passed = links.filter((link) => this.#section(link)?.getBoundingClientRect().top <= line)

    if (scrollTop === 0) this.#mark(links[0])
    else this.#mark(atEnd ? links.at(-1) : passed.at(-1) ?? links[0])
  }

  #section(link) {
    return document.getElementById(link.hash.slice(1))
  }

  #mark(current) {
    this.linkTargets.forEach((link) => {
      if (link === current) link.setAttribute("aria-current", "location")
      else link.removeAttribute("aria-current")
    })
  }
}
