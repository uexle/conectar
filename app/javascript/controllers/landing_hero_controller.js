import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["text"]
  static values = { light: String, dark: String }

  connect() {
    this.systemTheme = matchMedia("(prefers-color-scheme: dark)")
    this.reducedMotion = matchMedia("(prefers-reduced-motion: reduce)")
    this.update = () => this.#change()
    this.systemTheme.addEventListener("change", this.update)
    this.reducedMotion.addEventListener("change", this.update)
    this.themeObserver = new MutationObserver(this.update)
    this.themeObserver.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] })
    this.refresh()
    this.element.dataset.headlineReady = ""
  }

  disconnect() {
    this.themeObserver.disconnect()
    this.systemTheme.removeEventListener("change", this.update)
    this.reducedMotion.removeEventListener("change", this.update)
    clearTimeout(this.timer)
  }

  refresh() {
    const headline = this.#headline()
    this.element.setAttribute("aria-label", headline)
    if (headline !== this.destination || !this.typing) {
      this.#showStatic(headline)
    } else {
      this.#render(this.displayed)
    }
  }

  #headline() {
    const theme = document.documentElement.dataset.theme
    return theme === "conectar-dark" || (!theme && this.systemTheme.matches) ? this.darkValue : this.lightValue
  }

  #change() {
    const headline = this.#headline()
    if (this.reducedMotion.matches) {
      this.element.setAttribute("aria-label", headline)
      this.#showStatic(headline)
      return
    }
    if (headline === this.destination) return

    clearTimeout(this.timer)
    const current = this.displayed
    this.destination = headline
    this.element.setAttribute("aria-label", headline)
    this.#type(current, true)
  }

  #showStatic(headline) {
    clearTimeout(this.timer)
    this.destination = headline
    this.displayed = headline
    this.typing = false
    this.textTarget.hidden = true
    delete this.element.dataset.headlineAnimated
  }

  #type(current, deleting) {
    if (current === this.destination && !deleting) {
      this.#showStatic(current)
      return
    }

    if (!current.length) deleting = false
    this.#render(current)
    const characters = Array.from(deleting ? current : this.destination)
    const length = Array.from(current).length
    const next = characters.slice(0, length + (deleting ? -1 : 1)).join("")
    const delay = deleting ? 25 + Math.random() * 10 : 45 + Math.random() * 15
    this.timer = setTimeout(() => this.#type(next, deleting), delay)
  }

  #render(text) {
    this.displayed = text
    this.typing = true
    this.element.dataset.headlineAnimated = ""
    this.textTarget.hidden = false

    const words = text.split(" ")
    const cursor = document.createElement("span")
    cursor.className = "landing-composition-headline whitespace-nowrap"
    cursor.textContent = words.splice(-2).join(" ")
    this.textTarget.replaceChildren(words.length ? words.join(" ") + " " : "", cursor)
  }
}
