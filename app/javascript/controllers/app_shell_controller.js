import { Controller } from "@hotwired/stimulus"
import { saveCollapsed, showCollapsed, readCookie, writeCookie } from "sidebar_state"

const RECENT_NAV_COOKIE = "recent_nav"
const RECENT_NAV_LIMIT = 6

// The docked sidebar's rail: the state is `data-collapsed` on the aside, kept in a cookie the server
// reads on the next render (sidebar_state). It also records the menu the person opened for Continue on
// the tenant home: `[[key, unix time], …]`, newest first, next to the records the server records when one
// opens (Organizations::RecentNav). A plain key is the first format, kept with no time.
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

    const entries = this.#recentNavEntries().filter(([ item ]) => item !== key)
    entries.unshift([ key, Math.floor(Date.now() / 1000) ])
    writeCookie(RECENT_NAV_COOKIE, encodeURIComponent(JSON.stringify(entries.slice(0, RECENT_NAV_LIMIT))))
  }

  #currentNavKey() {
    for (const link of this.element.querySelectorAll("a[data-nav-key]")) {
      if (link.dataset.navKey !== "home" && link.pathname === window.location.pathname) return link.dataset.navRecent || link.dataset.navKey
    }

    return null
  }

  #recentNavEntries() {
    try {
      const parsed = JSON.parse(readCookie(RECENT_NAV_COOKIE) || "[]")
      if (!Array.isArray(parsed)) return []

      return parsed.map((entry) => Array.isArray(entry) ? [ String(entry[0]), Number.isInteger(entry[1]) ? entry[1] : null ] : [ String(entry), null ])
    } catch {
      return []
    }
  }
}
