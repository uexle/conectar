import { Controller } from "@hotwired/stimulus"

const COLLAPSED_COOKIE = "chrome_collapsed"
const NAV_SCROLL_KEY = "chrome_nav_scroll"
const RECENT_NAV_COOKIE = "recent_nav"
const RECENT_NAV_LIMIT = 5
const NAV_SECTIONS_COOKIE = "chrome_nav_sections"

export default class extends Controller {
  static targets = [ "query", "item", "project", "projectTrigger", "nav", "sectionToggle" ]
  static values = {
    collapsed: { type: Boolean, default: false },
    mode: { type: String, default: "desktop" }
  }
  #desktopQuery
  #railQuery
  #boundShortcut
  #boundEscape
  #boundSyncMode
  #boundNavScroll
  #navObserver
  #suppressDismiss = false
  #ready = false

  connect() {
    this.#desktopQuery = window.matchMedia("(min-width: 1024px)")
    this.#railQuery = window.matchMedia("(min-width: 768px)")
    this.modeValue = this.#currentMode()
    if (this.modeValue !== "desktop") this.collapsedValue = true
    this.#boundShortcut = (event) => this.shortcut(event)
    this.#boundEscape = (event) => this.#escape(event)
    this.#boundSyncMode = () => this.#syncMode()
    this.#boundNavScroll = () => this.#rememberNavScroll()
    window.addEventListener("keydown", this.#boundShortcut)
    window.addEventListener("keydown", this.#boundEscape)
    this.#desktopQuery.addEventListener("change", this.#boundSyncMode)
    this.#railQuery.addEventListener("change", this.#boundSyncMode)
    if (this.hasNavTarget) {
      this.navTarget.addEventListener("scroll", this.#boundNavScroll, { passive: true })
      this.#navObserver = new ResizeObserver(() => this.#syncNavOverflow())
      this.#navObserver.observe(this.navTarget)
    }
    this.#syncDom()
    this.#ready = true
    // Só anima as mudanças seguintes: o 1.º quadro já nasce no estado do cookie.
    requestAnimationFrame(() => { this.element.dataset.motion = "on" })
    this.#rememberRecentVisit()
    this.#alignNav()
  }

  disconnect() {
    this.#rememberNavScroll()
    this.#ready = false
    window.removeEventListener("keydown", this.#boundShortcut)
    window.removeEventListener("keydown", this.#boundEscape)
    this.#desktopQuery.removeEventListener("change", this.#boundSyncMode)
    this.#railQuery.removeEventListener("change", this.#boundSyncMode)
    if (this.hasNavTarget) this.navTarget.removeEventListener("scroll", this.#boundNavScroll)
    this.#navObserver?.disconnect()
    document.body.classList.remove("overflow-hidden")
  }

  collapsedValueChanged() {
    if (this.#ready) this.#rememberNavScroll()
    this.#syncDom()
    if (this.#ready) this.#alignNav()
  }

  modeValueChanged() {
    if (this.#ready) this.#rememberNavScroll()
    this.#syncDom()
    if (this.#ready) this.#alignNav()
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
    this.#applyVisibility()
  }

  toggleSection(event) {
    const key = event.currentTarget.dataset.section
    const open = !this.#sectionOpen(key)
    const fromRail = event.currentTarget.closest("[data-section-rail]") !== null
    this.#setSectionOpen(key, open)
    this.#persistSection(key, open)
    if (open && fromRail) this.#focusFirstLeaf(key)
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

  // Sem texto na busca, os leaves de uma secção fechada ficam ocultos; com texto, só conta o que casa.
  #applyVisibility() {
    const query = this.hasQueryTarget ? this.queryTarget.value.trim().toLowerCase() : ""
    const shown = new Set()
    this.itemTargets.forEach((item) => {
      const section = item.dataset.section
      item.hidden = query !== ""
        ? !(item.dataset.label || "").includes(query)
        : Boolean(section) && !this.#sectionOpen(section)
      if (section && !item.hidden) shown.add(section)
    })
    this.element.querySelectorAll("[data-section-part]").forEach((part) => {
      part.hidden = query !== "" && !shown.has(part.dataset.sectionPart)
    })
  }

  #sectionOpen(key) {
    const toggle = this.sectionToggleTargets.find((target) => target.dataset.section === key)
    return toggle ? toggle.getAttribute("aria-expanded") === "true" : true
  }

  #setSectionOpen(key, open) {
    this.sectionToggleTargets
      .filter((target) => target.dataset.section === key)
      .forEach((target) => target.setAttribute("aria-expanded", String(open)))
    this.element.querySelectorAll(`[data-section-rail="${CSS.escape(key)}"]`).forEach((rail) => {
      rail.dataset.open = String(open)
    })
    this.#applyVisibility()
    this.#syncNavOverflow()
  }

  #focusFirstLeaf(key) {
    const leaf = this.itemTargets.find((item) => item.dataset.section === key && !item.hidden)
    leaf?.querySelector("a")?.focus()
  }

  #persistSection(key, open) {
    let state = {}
    try {
      const parsed = JSON.parse(this.#readCookie(NAV_SECTIONS_COOKIE))
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) state = parsed
    } catch { /* cookie ausente ou inválido: recomeça vazio */ }
    state[key] = open
    const secure = window.isSecureContext ? "; Secure" : ""
    const value = encodeURIComponent(JSON.stringify(state))
    document.cookie = `${NAV_SECTIONS_COOKIE}=${value}; Path=/; SameSite=Lax; Max-Age=31536000${secure}`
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
    return this.#readCookie(COLLAPSED_COOKIE)
  }

  #rememberRecentVisit() {
    const key = this.#currentNavKey()
    if (!key) return

    const keys = this.#recentNavKeys().filter((item) => item !== key)
    keys.unshift(key)
    this.#writeRecentNav(keys.slice(0, RECENT_NAV_LIMIT))
  }

  #currentNavKey() {
    const path = window.location.pathname
    for (const item of this.itemTargets) {
      const key = item.dataset.key
      if (!key || key === "home") continue

      const link = item.querySelector("a[href]")
      if (link && link.pathname === path) return key
    }

    return null
  }

  #recentNavKeys() {
    try {
      const raw = this.#readCookie(RECENT_NAV_COOKIE)
      if (!raw) return []

      const parsed = JSON.parse(raw)
      return Array.isArray(parsed) ? parsed.map(String) : []
    } catch {
      return []
    }
  }

  #writeRecentNav(keys) {
    const secure = window.isSecureContext ? "; Secure" : ""
    const value = encodeURIComponent(JSON.stringify(keys))
    document.cookie = `${RECENT_NAV_COOKIE}=${value}; Path=/; SameSite=Lax; Max-Age=31536000${secure}`
  }

  #readCookie(name) {
    const prefix = `${name}=`
    const entry = document.cookie.split("; ").find((row) => row.startsWith(prefix))
    if (!entry) return ""

    try {
      return decodeURIComponent(entry.slice(prefix.length))
    } catch {
      return entry.slice(prefix.length)
    }
  }

  #rememberNavScroll() {
    if (!this.hasNavTarget) return

    this.#syncNavOverflow()

    try {
      sessionStorage.setItem(NAV_SCROLL_KEY, String(this.navTarget.scrollTop))
    } catch { /* private mode / quota */ }
  }

  #readNavScroll() {
    try {
      return sessionStorage.getItem(NAV_SCROLL_KEY)
    } catch {
      return null
    }
  }

  #alignNav(tries = 0) {
    if (!this.hasNavTarget) return

    requestAnimationFrame(() => {
      const list = this.navTarget
      if (list.getBoundingClientRect().height === 0) {
        if (tries < 30) this.#alignNav(tries + 1)
        return
      }

      const saved = this.#readNavScroll()
      if (saved != null) list.scrollTop = Number.parseInt(saved, 10) || 0

      const current = list.querySelector("[aria-current=page]")
      if (current) {
        const listRect = list.getBoundingClientRect()
        const itemRect = current.getBoundingClientRect()
        if (itemRect.top < listRect.top) {
          list.scrollTop -= listRect.top - itemRect.top
        } else if (itemRect.bottom > listRect.bottom) {
          list.scrollTop += itemRect.bottom - listRect.bottom
        }
      }

      this.#rememberNavScroll()
      this.#syncNavOverflow()
    })
  }

  #syncNavOverflow() {
    if (!this.hasNavTarget) return

    const list = this.navTarget
    const overflow = list.scrollHeight - list.clientHeight > 1
    list.toggleAttribute("data-overflow-start", overflow && list.scrollTop > 1)
    list.toggleAttribute("data-overflow-end", overflow && list.scrollTop + list.clientHeight < list.scrollHeight - 1)
  }
}
