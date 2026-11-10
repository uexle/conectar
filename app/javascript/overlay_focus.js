// Full-screen Turbo frames cover the surrounding page. Keep its controls out of the
// focus order with native inert, and clear that state before Turbo caches the page.
export class OverlayFocus {
  #background = []
  #frame = null

  sync(frame, title) {
    if (!frame.childElementCount || getComputedStyle(frame).position !== "fixed") {
      this.clear()
      return
    }

    this.#frame = frame
    for (let node = frame; node !== document.body; node = node.parentElement) {
      for (const sibling of node.parentElement.children) {
        if (sibling !== node && sibling instanceof HTMLElement && !sibling.inert) {
          sibling.inert = true
          this.#background.push(sibling)
        }
      }
    }

    if (title) {
      frame.setAttribute("role", "dialog")
      frame.setAttribute("aria-modal", "true")
      frame.setAttribute("aria-labelledby", title.id)
    } else {
      this.#clearLabel()
    }
    if (!frame.contains(document.activeElement)) (title || frame.querySelector("button"))?.focus()
  }

  clear() {
    this.#background.forEach((element) => { element.inert = false })
    this.#background = []
    this.#clearLabel()
    this.#frame = null
  }

  #clearLabel() {
    this.#frame?.removeAttribute("role")
    this.#frame?.removeAttribute("aria-modal")
    this.#frame?.removeAttribute("aria-labelledby")
  }
}
