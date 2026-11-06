// Page transitions of the shell (style.md § Movimento da casca). Before every render of Turbo Drive
// this module:
// - puts the sidebar in the state of the `chrome_collapsed` cookie, so a cached preview or a page
//   restored by Back never shows it the other way;
// - names the crumbs of the top bar after their labels, so a crumb both pages share stays put;
// - tells the CSS what kind of move it is, on html[data-nav]: deeper, up, sibling, same, shell or none;
// - and, when there is a move, runs the swap inside a View Transition. Turbo's own (the
//   view-transition meta) is not used: it keeps the visit open until the animation ends, and in that
//   time Turbo drops a refresh by broadcast and a frame clicked meanwhile. Here Turbo only waits for
//   the new body to be in place.

const COLLAPSED_COOKIE = "chrome_collapsed"

const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
let shownUrl = new URL(window.location.href)
let pendingVisit = null

document.addEventListener("turbo:visit", ({ detail }) => {
  pendingVisit = { url: new URL(detail.url, window.location.href), action: detail.action }
})

document.addEventListener("turbo:load", () => {
  shownUrl = new URL(window.location.href)
  nameCrumbs(document.body)
})

document.addEventListener("turbo:before-render", ({ detail }) => {
  const { newBody, renderMethod, render } = detail
  syncSidebar(newBody)
  nameCrumbs(newBody)
  const kind = navigationKind(newBody, renderMethod)
  document.documentElement.dataset.nav = kind
  if (kind === "none" || !document.startViewTransition || reducedMotion.matches) return

  detail.render = async (currentBody, nextBody) => {
    await document.startViewTransition(() => render(currentBody, nextBody)).updateCallbackDone
  }
})

// Only the first render of a visit moves (Turbo's own rule): the answer after a preview, a form
// rendered again with errors, a stream or a morph refresh change the page in place.
function navigationKind(newBody, renderMethod) {
  const visit = pendingVisit
  pendingVisit = null
  if (!visit || renderMethod === "morph" || visit.action === "restore") return "none"
  if (sameAddress(visit.url)) return "none"

  const shellBefore = hasShell(document.body)
  if (shellBefore !== hasShell(newBody)) return "shell"
  if (!shellBefore) return "sibling"

  const before = trail(document.body)
  const after = trail(newBody)
  if (sameList(before, after)) return stepKind(document.body, newBody) || "same"
  // Same subject in another mode (Data ⇄ Structure): the trail ends in the same crumb.
  if (before.length > 0 && before.at(-1) === after.at(-1)) return "same"
  if (startsWith(after, before)) return "deeper"
  if (startsWith(before, after)) return "up"
  return "sibling"
}

function sameAddress(url) {
  return url.pathname === shownUrl.pathname && url.search === shownUrl.search
}

function hasShell(body) {
  return body.querySelector("#app-shell-sidebar") !== null
}

function trail(body) {
  return Array.from(body.querySelectorAll("#shell-trail [data-crumb]"), (crumb) => crumb.dataset.crumb)
}

// The setup wizard keeps its address and changes ?step=: forward and back follow the step's position.
function stepKind(oldBody, newBody) {
  const before = Number(oldBody.querySelector("[data-step-current]")?.dataset.stepCurrent)
  const after = Number(newBody.querySelector("[data-step-current]")?.dataset.stepCurrent)
  if (!before || !after || before === after) return null

  return after > before ? "deeper" : "up"
}

function sameList(a, b) {
  return a.length === b.length && a.every((item, index) => item === b[index])
}

function startsWith(list, prefix) {
  return prefix.length > 0 && list.length > prefix.length && prefix.every((item, index) => item === list[index])
}

// A name may appear once per page, or the browser drops the whole transition.
function nameCrumbs(body) {
  const used = new Set()
  body.querySelectorAll("#shell-trail [data-crumb]").forEach((crumb) => {
    const name = `crumb-${hash(crumb.dataset.crumb)}`
    if (used.has(name)) return

    used.add(name)
    crumb.style.viewTransitionName = name
    crumb.style.viewTransitionClass = "crumb"
  })
}

// Labels carry any character; a name is an identifier.
function hash(text) {
  let value = 5381
  for (const char of text) value = ((value * 33) ^ char.codePointAt(0)) >>> 0
  return value.toString(36)
}

function syncSidebar(body) {
  const sidebar = body.querySelector("#app-shell-sidebar")
  if (!sidebar) return

  const collapsed = readCookie(COLLAPSED_COOKIE) === "1"
  if (sidebar.dataset.collapsed === String(collapsed)) return

  sidebar.dataset.collapsed = String(collapsed)
  const toggle = sidebar.querySelector("[data-app-shell-target~='toggle']")
  if (!toggle) return

  toggle.setAttribute("aria-expanded", String(!collapsed))
  toggle.setAttribute("aria-label", collapsed ? toggle.dataset.appShellExpandLabel : toggle.dataset.appShellCollapseLabel)
}

function readCookie(name) {
  const entry = document.cookie.split("; ").find((row) => row.startsWith(`${name}=`))
  return entry ? entry.slice(name.length + 1) : ""
}

nameCrumbs(document.body)
