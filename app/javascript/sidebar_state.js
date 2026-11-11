// The docked sidebar's state, kept in a cookie the server reads on the next render. The shell's
// controller (app_shell) writes it; page_transitions puts it on every body before Turbo renders it,
// so a cached preview or a page restored by Back never shows the sidebar the other way.
const COLLAPSED_COOKIE = "chrome_collapsed"

export function collapsedInCookie() {
  return readCookie(COLLAPSED_COOKIE) === "1"
}

export function saveCollapsed(collapsed) {
  writeCookie(COLLAPSED_COOKIE, collapsed ? "1" : "0")
}

// The aside's data-collapsed and its toggle's state and name.
export function showCollapsed(sidebar, collapsed) {
  sidebar.dataset.collapsed = String(collapsed)
  const toggle = sidebar.querySelector("[data-app-shell-target~='toggle']")
  if (!toggle) return

  toggle.setAttribute("aria-expanded", String(!collapsed))
  toggle.setAttribute("aria-label", collapsed ? toggle.dataset.appShellExpandLabel : toggle.dataset.appShellCollapseLabel)
}

export function readCookie(name) {
  const entry = document.cookie.split("; ").find((row) => row.startsWith(`${name}=`))
  if (!entry) return ""

  const value = entry.slice(name.length + 1)
  try {
    return decodeURIComponent(value)
  } catch {
    return value
  }
}

export function writeCookie(name, value) {
  const secure = window.isSecureContext ? "; Secure" : ""
  document.cookie = `${name}=${value}; Path=/; SameSite=Lax; Max-Age=31536000${secure}`
}
