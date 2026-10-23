import { Controller } from "@hotwired/stimulus"

const COLLAPSED_COOKIE = "chrome_collapsed"
const RECENT_NAV_COOKIE = "recent_nav"
const RECENT_NAV_LIMIT = 5

// The docked sidebar's rail: the state is `data-collapsed` on the aside, kept in a cookie the server
// reads on the next render. It also records the menu the person opened for the "Recents" cards of
// the tenant home, which the old sidebar did and the home still reads.
export default class extends Controller {
  static targets = [ "sidebar", "toggle" ]

  connect() {
    this.#rememberRecentVisit()
  }

  toggle() {
    const collapsed = this.sidebarTarget.dataset.collapsed !== "true"
    this.sidebarTarget.dataset.collapsed = String(collapsed)
    this.toggleTarget.setAttribute("aria-expanded", String(!collapsed))
    this.toggleTarget.setAttribute("aria-label", collapsed ? this.toggleTarget.dataset.appShellExpandLabel : this.toggleTarget.dataset.appShellCollapseLabel)
    this.#write(COLLAPSED_COOKIE, collapsed ? "1" : "0")
  }

  #rememberRecentVisit() {
    const key = this.#currentNavKey()
    if (!key) return

    const keys = this.#recentNavKeys().filter((item) => item !== key)
    keys.unshift(key)
    this.#write(RECENT_NAV_COOKIE, encodeURIComponent(JSON.stringify(keys.slice(0, RECENT_NAV_LIMIT))))
  }

  #currentNavKey() {
    for (const link of this.element.querySelectorAll("a[data-nav-key]")) {
      if (link.dataset.navKey !== "home" && link.pathname === window.location.pathname) return link.dataset.navKey
    }

    return null
  }

  #recentNavKeys() {
    try {
      const parsed = JSON.parse(this.#read(RECENT_NAV_COOKIE) || "[]")
      return Array.isArray(parsed) ? parsed.map(String) : []
    } catch {
      return []
    }
  }

  #write(name, value) {
    const secure = window.isSecureContext ? "; Secure" : ""
    document.cookie = `${name}=${value}; Path=/; SameSite=Lax; Max-Age=31536000${secure}`
  }

  #read(name) {
    const entry = document.cookie.split("; ").find((row) => row.startsWith(`${name}=`))
    if (!entry) return ""

    const value = entry.slice(name.length + 1)
    try {
      return decodeURIComponent(value)
    } catch {
      return value
    }
  }
}
