import { Controller } from "@hotwired/stimulus"
import { saveCollapsed, showCollapsed, readCookie, writeCookie } from "sidebar_state"

const RECENT_NAV_COOKIE = "recent_nav"
const RECENT_NAV_LIMIT = 5

// The docked sidebar's rail: the state is `data-collapsed` on the aside, kept in a cookie the server
// reads on the next render (sidebar_state). It also records the menu the person opened for the "Recents" cards of
// the tenant home, which the old sidebar did and the home still reads.
export default class extends Controller {
  static targets = [ "sidebar" ]

  connect() {
    this.#rememberRecentVisit()
  }

  toggle() {
    const collapsed = this.sidebarTarget.dataset.collapsed !== "true"
    showCollapsed(this.sidebarTarget, collapsed)
    saveCollapsed(collapsed)
  }

  #rememberRecentVisit() {
    const key = this.#currentNavKey()
    if (!key) return

    const keys = this.#recentNavKeys().filter((item) => item !== key)
    keys.unshift(key)
    writeCookie(RECENT_NAV_COOKIE, encodeURIComponent(JSON.stringify(keys.slice(0, RECENT_NAV_LIMIT))))
  }

  #currentNavKey() {
    for (const link of this.element.querySelectorAll("a[data-nav-key]")) {
      if (link.dataset.navKey !== "home" && link.pathname === window.location.pathname) return link.dataset.navKey
    }

    return null
  }

  #recentNavKeys() {
    try {
      const parsed = JSON.parse(readCookie(RECENT_NAV_COOKIE) || "[]")
      return Array.isArray(parsed) ? parsed.map(String) : []
    } catch {
      return []
    }
  }
}
