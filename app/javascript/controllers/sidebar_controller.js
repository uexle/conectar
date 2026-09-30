import { Controller } from "@hotwired/stimulus"

const COLLAPSED_COOKIE = "chrome_collapsed"

export default class extends Controller {
  static targets = [ "query", "item", "project", "projectTrigger" ]
  static values = {
    collapsed: { type: Boolean, default: false },
    mode: { type: String, default: "desktop" }
  }
  #desktopQuery
  #railQuery
  #boundShortcut
  #boundEscape
  #boundSyncMode
  #suppressDismiss = false

  connect() {
    this.#desktopQuery = window.matchMedia("(min-width: 1024px)")
    this.#railQuery = window.matchMedia("(min-width: 768px)")
    this.modeValue = this.#currentMode()
    if (this.modeValue !== "desktop") this.collapsedValue = true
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
    this.#persist()
  }

  expand() {
    this.#armDismissGuard()
    this.collapsedValue = false
    this.#persist()
  }

  collapse() {
    if (this.#suppressDismiss) return

    this.collapsedValue = true
    this.#persist()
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
    this.#armDismissGuard()
    this.collapsedValue = false
    this.#persist()
    requestAnimationFrame(() => this.queryTarget.focus())
  }

  openProject() {
    this.#armDismissGuard()
    this.collapsedValue = false
    this.#persist()
    this.#revealProjectMenu()
  }

  #revealProjectMenu(tries = 0) {
    if (!this.hasProjectTriggerTarget || !this.hasProjectTarget) return

    if (this.projectTriggerTarget.offsetWidth === 0 && tries < 30) {
      requestAnimationFrame(() => this.#revealProjectMenu(tries + 1))
      return
    }

    if (this.projectTarget.matches(":popover-open")) return

    try {
      this.projectTarget.showPopover({ source: this.projectTriggerTarget })
    } catch {
      this.projectTarget.showPopover()
    }
  }

  #armDismissGuard() {
    this.#suppressDismiss = true
    setTimeout(() => { this.#suppressDismiss = false }, 0)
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
    this.collapsedValue = next === "desktop" ? this.#preferredCollapsed() : true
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

  #preferredCollapsed() {
    return this.#cookieValue() === "1"
  }

  #persist() {
    const secure = window.isSecureContext ? "; Secure" : ""
    document.cookie = `${COLLAPSED_COOKIE}=${this.collapsedValue ? "1" : "0"}; Path=/; SameSite=Lax; Max-Age=31536000${secure}`
  }

  #cookieValue() {
    const prefix = `${COLLAPSED_COOKIE}=`
    const entry = document.cookie.split("; ").find((row) => row.startsWith(prefix))
    return entry ? entry.slice(prefix.length) : ""
  }
}
