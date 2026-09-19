import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "query", "item" ]
  static values = {
    collapsed: { type: Boolean, default: false },
    mode: { type: String, default: "desktop" }
  }
  #desktopQuery
  #railQuery
  #boundShortcut
  #boundEscape
  #boundSyncMode

  connect() {
    this.#desktopQuery = window.matchMedia("(min-width: 1024px)")
    this.#railQuery = window.matchMedia("(min-width: 768px)")
    this.modeValue = this.#currentMode()
    this.collapsedValue = this.modeValue !== "desktop"
    this.#boundShortcut = (event) => this.shortcut(event)
    this.#boundEscape = (event) => this.#escape(event)
    this.#boundSyncMode = () => this.#syncMode()
    window.addEventListener("keydown", this.#boundShortcut)
    window.addEventListener("keydown", this.#boundEscape)
    this.#desktopQuery.addEventListener("change", this.#boundSyncMode)
    this.#railQuery.addEventListener("change", this.#boundSyncMode)
    this.#syncDom()
  }

  disconnect() {
    window.removeEventListener("keydown", this.#boundShortcut)
    window.removeEventListener("keydown", this.#boundEscape)
    this.#desktopQuery.removeEventListener("change", this.#boundSyncMode)
    this.#railQuery.removeEventListener("change", this.#boundSyncMode)
    document.body.classList.remove("overflow-hidden")
  }

  collapsedValueChanged() {
    this.#syncDom()
  }

  modeValueChanged() {
    this.#syncDom()
  }

  toggle() {
    this.collapsedValue = !this.collapsedValue
  }

  expand() {
    this.collapsedValue = false
  }

  collapse() {
    this.collapsedValue = true
  }

  shortcut(event) {
    if (!(event.ctrlKey || event.metaKey) || event.key.toLowerCase() !== "k") return

    event.preventDefault()
    this.openSearch()
  }

  filter() {
    const query = this.queryTarget.value.trim().toLowerCase()
    this.itemTargets.forEach((item) => {
      item.hidden = query !== "" && !(item.dataset.label || "").includes(query)
    })
  }

  openSearch() {
    this.expand()
    requestAnimationFrame(() => this.queryTarget.focus())
  }

  #currentMode() {
    if (this.#desktopQuery.matches) return "desktop"
    if (this.#railQuery.matches) return "rail"
    return "bar"
  }

  #syncMode() {
    const next = this.#currentMode()
    if (next === this.modeValue) return

    this.modeValue = next
    this.collapsedValue = next !== "desktop"
  }

  #escape(event) {
    if (event.key !== "Escape") return
    if (this.#shell() !== "overlay") return

    event.preventDefault()
    this.collapse()
  }

  #shell() {
    if (this.modeValue === "bar") return this.collapsedValue ? "bar" : "overlay"
    if (this.modeValue === "rail") return this.collapsedValue ? "rail" : "overlay"
    return this.collapsedValue ? "rail" : "expanded"
  }

  #syncDom() {
    this.element.dataset.collapsed = this.collapsedValue
    this.element.dataset.mode = this.modeValue
    this.element.dataset.shell = this.#shell()
    document.body.classList.toggle("overflow-hidden", this.#shell() === "overlay")
  }
}
