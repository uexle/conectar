import { Controller } from "@hotwired/stimulus"

const FOCUSABLE = "a[href], button:not(:disabled), input:not(:disabled), select:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex='-1'])"
const SHOW_DELAY = 400
const HIDE_DELAY = 100

// Shows the tip on keyboard focus at once and on hover after a pause; Esc, leaving and scrolling
// hide it. The pointer can move onto the tip without it closing (WCAG 1.4.13), touch never opens it.
export default class extends Controller {
  static targets = [ "tip" ]
  static values = { open: Boolean, anchor: String }
  #timer = null

  connect() {
    // Through the CSSOM: the CSP drops an inline style="" attribute.
    if (this.anchorValue) {
      this.element.style.setProperty("anchor-name", this.anchorValue)
      this.tipTarget.style.setProperty("position-anchor", this.anchorValue)
    }
    this.#control?.setAttribute("aria-describedby", this.tipTarget.id)
    if (this.openValue) this.#show()
  }

  disconnect() {
    clearTimeout(this.#timer)
    window.removeEventListener("scroll", this.hide, true)
  }

  enter(event) {
    if (event.pointerType === "touch" || !this.#control) return

    clearTimeout(this.#timer)
    if (!this.#shown) this.#timer = setTimeout(() => this.#show(), SHOW_DELAY)
  }

  leave() {
    clearTimeout(this.#timer)
    this.#timer = setTimeout(() => this.hide(), HIDE_DELAY)
  }

  focus(event) {
    if (!event.target.matches(":focus-visible")) return

    clearTimeout(this.#timer)
    this.#show()
  }

  blur() {
    clearTimeout(this.#timer)
    this.hide()
  }

  key(event) {
    if (event.key !== "Escape" || !this.#shown) return

    event.preventDefault()
    event.stopPropagation()
    this.hide()
  }

  hide = () => {
    clearTimeout(this.#timer)
    window.removeEventListener("scroll", this.hide, true)
    if (this.#shown) this.tipTarget.hidePopover()
  }

  get #shown() {
    return this.tipTarget.matches(":popover-open")
  }

  get #control() {
    return Array.from(this.element.querySelectorAll(FOCUSABLE)).find((node) => !this.tipTarget.contains(node))
  }

  #show() {
    if (this.#shown) return

    this.tipTarget.showPopover()
    window.addEventListener("scroll", this.hide, true)
  }
}
