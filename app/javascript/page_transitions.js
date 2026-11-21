// Page transitions of the shell (style.md § Movimento da casca). Before every render of Turbo Drive
// this module:
// - puts the sidebar in the state of the `chrome_collapsed` cookie, so a cached preview or a page
//   restored by Back never shows it the other way;
// - names the crumbs of the top bar after their labels, so a crumb both pages share stays put;
// - names the parts both pages mark with the same data-transition-keep (a header, the tabs, the
//   steps), so they stay put and only what is under them moves;
// - names each data-transition-part (the builder's canvas and panels), so it moves on its own: grows
//   into its new place, or slides in from its side when the other page does not have it;
// - tells the CSS what kind of move it is, on html[data-nav]: deeper, up, sibling, same, shell or none;
// - and, when there is a move, runs the swap inside a View Transition. Turbo's own (the
//   view-transition meta) is not used: it keeps the visit open until the animation ends, and in that
//   time Turbo drops a refresh by broadcast and a frame clicked meanwhile. Here Turbo only waits for
//   the new body to be in place.

import { collapsedInCookie, showCollapsed } from "sidebar_state"

const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
let shownUrl = new URL(window.location.href)
let pendingVisit = null
let running = null
let closingDrawer = null

document.addEventListener("turbo:visit", ({ detail }) => {
  pendingVisit = { url: new URL(detail.url, window.location.href), action: detail.action }
  // A visit from a drawer (the mobile navigation) slides it out before the page changes.
  const drawer = document.querySelector("dialog[data-drawer][open]")
  if (drawer) {
    drawer.close()
    closingDrawer = reducedMotion.matches ? null : Promise.allSettled(drawer.getAnimations().map((animation) => animation.finished))
  }
})

document.addEventListener("turbo:load", () => {
  shownUrl = new URL(window.location.href)
})

document.addEventListener("turbo:before-render", ({ detail }) => {
  const { newBody, renderMethod, render } = detail
  syncSidebar(newBody)
  nameCrumbs(newBody)
  // The answer that follows a cached preview can come while the preview still moves (at once, when
  // the hover already prefetched it). Replacing the body then would end the transition halfway, so
  // the answer is morphed into the preview: the moving parts, the focus and what was typed stay, and
  // nothing waits. A new visit (Back, a click) always says its own kind.
  if (pendingVisit === null && running) {
    nameKept(document.body, newBody)
    nameParts(newBody)
    detail.render = (currentBody, nextBody) => Turbo.morphBodyElements(currentBody, nextBody)
    return
  }

  const kind = navigationKind(newBody, renderMethod)
  document.documentElement.dataset.nav = kind
  const auth = kind.startsWith("auth-")
  const animate = kind !== "none" && document.startViewTransition && (auth || !reducedMotion.matches)
  const drawerClosed = closingDrawer
  closingDrawer = null
  if (!animate && !drawerClosed) return

  if (animate) {
    nameKept(document.body, newBody)
    nameParts(document.body)
    nameParts(newBody)
  }
  detail.render = async (currentBody, nextBody) => {
    if (drawerClosed) await drawerClosed
    if (!animate) return render(currentBody, nextBody)

    const transition = document.startViewTransition(() => render(currentBody, nextBody))
    running = transition
    transition.finished.finally(() => { if (running === transition) running = null })
    await transition.updateCallbackDone
    // A page that opens a modal as it loads (?new=1, a form back with errors) does not move: the
    // pictures of the transition sit above the top layer, so the page would slide over its dialog.
    if (document.querySelector("dialog:modal")) transition.skipTransition()
  }
})

// Only the first render of a visit moves (Turbo's own rule): the answer after a preview, a form
// rendered again with errors, a stream or a morph refresh change the page in place.
function navigationKind(newBody, renderMethod) {
  const visit = pendingVisit
  pendingVisit = null
  if (!visit || renderMethod === "morph") return "none"

  const authBefore = document.body.querySelector("[data-auth-flow]")
  const authAfter = newBody.querySelector("[data-auth-flow]")
  if (authBefore && authAfter) return authKind(authBefore, authAfter)
  if (visit.action === "restore") return "none"

  const shellBefore = hasShell(document.body)
  if (shellBefore !== hasShell(newBody)) return "shell"
  // The same screen changes in place, except a step of the setup wizard.
  if (visit.url.pathname === shownUrl.pathname) return stepKind(document.body, newBody) || "none"
  if (!shellBefore) return "sibling"

  const before = trail(document.body)
  const after = trail(newBody)
  if (sameList(before, after)) return "same"
  // Same subject in another mode (Data ⇄ Structure): the trail ends in the same crumb.
  if (before.length > 0 && before.at(-1) === after.at(-1)) return "same"
  if (startsWith(after, before)) return "deeper"
  if (startsWith(before, after)) return "up"
  return "sibling"
}

function authKind(before, after) {
  const from = before.dataset.authFlow
  const to = after.dataset.authFlow
  const previous = Number(before.dataset.authStep)
  const next = Number(after.dataset.authStep)
  if (from === to && previous !== next) return next > previous ? "auth-forward" : "auth-back"

  const branches = ["code", "password", "google"]
  if (from === "sign_in" && branches.includes(to) && next === 1) return "auth-forward"
  if (to === "sign_in" && branches.includes(from)) return "auth-back"

  const oldWindow = before.querySelector("[data-auth-window]")?.dataset.authWindow
  const newWindow = after.querySelector("[data-auth-window]")?.dataset.authWindow
  return oldWindow !== newWindow ? "auth-window" : "none"
}

function hasShell(body) {
  return body.querySelector("#app-shell-sidebar") !== null
}

function trail(body) {
  return Array.from(body.querySelectorAll("#shell-trail [data-crumb]"), (crumb) => crumb.dataset.crumb)
}

// The setup wizard keeps its address and changes ?step= (or comes back to it after a form): forward
// and back follow the step's position.
function stepKind(oldBody, newBody) {
  const before = Number(oldBody.querySelector("[data-step-current]")?.dataset.stepCurrent)
  const after = Number(newBody.querySelector("[data-step-current]")?.dataset.stepCurrent)
  if (!before || !after || before === after) return null

  return after > before ? "deeper" : "up"
}

// Only a part both pages keep is named: alone it would be part of the page that moves.
function nameKept(oldBody, newBody) {
  const kept = (body) => new Map(Array.from(body.querySelectorAll("[data-transition-keep]"), (element) => [element.dataset.transitionKeep, element]))
  const before = kept(oldBody)
  const after = kept(newBody)
  for (const [key, element] of [...before, ...after]) {
    const shared = before.has(key) && after.has(key)
    element.style.viewTransitionName = shared ? `keep-${key}` : ""
    element.style.viewTransitionClass = shared ? "keep" : ""
  }
}

// data-transition-motion: "start" or "end" slides in from that side, "frame" changes size without
// stretching what it shows; none fades.
function nameParts(body) {
  const used = new Set()
  body.querySelectorAll("[data-transition-part]").forEach((part) => {
    const name = `part-${part.dataset.transitionPart}`
    if (used.has(name)) return

    used.add(name)
    part.style.viewTransitionName = name
    part.style.viewTransitionClass = ["part", part.dataset.transitionMotion].filter(Boolean).join(" ")
  })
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
  const collapsed = collapsedInCookie()
  if (sidebar && sidebar.dataset.collapsed !== String(collapsed)) showCollapsed(sidebar, collapsed)
}

nameCrumbs(document.body)
