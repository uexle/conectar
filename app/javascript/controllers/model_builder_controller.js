import { Controller } from "@hotwired/stimulus"
import { OverlayFocus } from "overlay_focus"

// The model builder (ModelBuilder): the list of fields and keys, and the inspector in its frame.
// When the inspector shows something else the focus goes to it (the first control with an error,
// else its first control, else the title when it has none) and the list marks what is open; Esc closes a field or a key back to the table.
// While the frame loads it shows a skeleton, and an error with "Try again" when the request fails.
// After Back/Forward the inspector follows the address. A change not saved in the inspector (or a
// form back with errors) disables Publish (by the pending pill) until it is saved or discarded.
// A refresh signalled meanwhile (a publication moved) waits for that too, so the edit is not lost.
export default class extends Controller {
  static targets = ["frame", "inspector", "title", "close", "form", "link", "skeleton", "error"]
  #key = null
  #overlay = new OverlayFocus()
  #selection = null
  #initial = null
  #dirty = false
  #held = false

  connect() {
    this.#key = this.#inspectorKey
    this.#selection = this.#shown
    this.syncBackground()
  }

  disconnect() {
    this.clearBackground()
  }

  syncBackground() {
    this.#overlay.sync(this.frameTarget, this.hasTitleTarget ? this.titleTarget : null)
  }

  clearBackground() {
    this.#overlay.clear()
  }

  // What the form holds when it arrives is what is saved, the baseline of "changed", unless it came
  // back with errors.
  formTargetConnected(form) {
    this.#initial = this.#unsaved ? "" : this.#serialized(form)
    this.track()
  }

  // A render on the same address (a save, an error) morphs the page: the form stays the same
  // element, so it gets a new baseline here.
  morphed() {
    if (this.hasFormTarget) this.formTargetConnected(this.formTarget)
    this.settle()
  }

  formTargetDisconnected() {
    this.#initial = null
    this.track()
  }

  escape(event) {
    if (event.key !== "Escape" || event.defaultPrevented || !this.hasCloseTarget) return
    if (document.querySelector("dialog[open]")) return

    event.preventDefault()
    this.closeTarget.click()
  }

  settle() {
    this.syncBackground()
    this.#mark()
    const key = this.#inspectorKey
    if (key === this.#key) return

    this.#key = key
    const previous = this.#selection
    this.#selection = this.#shown
    if (!this.hasInspectorTarget) return

    if (this.#selection === "table" && previous && previous !== "table") {
      const opener = this.linkTargets.find((link) => previous === link.dataset.selection || previous === `field-${link.dataset.selection}`)
      if (opener) {
        opener.focus()
        return
      }
    }

    const field = this.inspectorTarget.querySelector("[aria-invalid=true]") || this.#firstControl
    ;(field || (this.hasTitleTarget ? this.titleTarget : null))?.focus()
  }

  // A restored page (Back, Forward) can bring a snapshot whose inspector is not the one of its
  // address: the address wins.
  sync() {
    // A pending frame visit owns the next address. A load event for the previous visit
    // can arrive while the frame shows its skeleton and the address still points there.
    if (this.frameTarget.hasAttribute("busy")) return

    const params = new URL(window.location.href).searchParams
    const wanted = params.get("field") ? `field-${params.get("field")}` : params.get("key") ? `key-${params.get("key")}` : "table"
    if (this.#shown !== wanted && !this.#inspectorKey?.match(/-[0-9a-f]{8}$/)) this.frameTarget.src = window.location.href
    else this.settle()
  }

  loading(event) {
    if (event.target !== this.frameTarget) return

    this.#show(this.skeletonTarget)
  }

  failed(event) {
    if (event.target !== this.frameTarget) return

    this.#show(this.errorTarget)
  }

  // An answer without the frame: a redirect (the session ended) goes there; anything else is an error.
  missing(event) {
    event.preventDefault()
    const { response, visit } = event.detail
    if (response.redirected) visit(response)
    else this.#show(this.errorTarget)
  }

  retry() {
    if (this.frameTarget.src) this.frameTarget.reload()
    else window.location.reload()
  }

  close() {
    const url = new URL(window.location.href)
    for (const name of ["field", "key"]) url.searchParams.delete(name)
    Turbo.visit(url.toString(), { action: "replace" })
  }

  hold(event) {
    if (event.target.getAttribute("action") !== "refresh" || !this.#dirty) return

    event.preventDefault()
    this.#held = true
  }

  track() {
    const dirty = this.hasFormTarget && this.#initial !== null && this.#serialized(this.formTarget) !== this.#initial
    this.#dirty = dirty
    if (!dirty && this.#held) {
      this.#held = false
      Turbo.session.refresh(document.baseURI)
    }
    const publish = document.getElementById("model-builder-publish")
    const hint = document.getElementById("model-builder-publish-hint")
    // A blocked publication (data-blocked) stays disabled whatever the inspector holds.
    if (publish) publish.disabled = dirty || publish.hasAttribute("data-blocked")
    if (hint) hint.hidden = !dirty
  }

  #serialized(form) {
    const data = new FormData(form)
    data.delete("authenticity_token")
    data.delete("_method")
    return Array.from(data.entries()).map(([key, value]) => `${key}=${value}`).join("&")
  }

  get #unsaved() {
    return this.hasInspectorTarget && this.inspectorTarget.hasAttribute("data-unsaved")
  }

  // The first control that can take the focus: enabled and shown (schema-attribute hides the others).
  get #firstControl() {
    if (!this.hasFormTarget) return null

    return Array.from(this.formTarget.querySelectorAll("input:not([type=hidden]), select, textarea"))
      .find((control) => !control.disabled && control.getClientRects().length > 0) || null
  }

  get #inspectorKey() {
    return this.hasInspectorTarget ? this.inspectorTarget.dataset.key : null
  }

  get #shown() {
    if (!this.hasInspectorTarget) return null
    const { mode, selected } = this.inspectorTarget.dataset
    return mode === "table" ? "table" : `${mode}-${selected}`
  }

  #mark() {
    const shown = this.#shown
    this.linkTargets.forEach((link) => {
      const selection = link.dataset.selection
      if (shown === selection || shown === `field-${selection}`) link.setAttribute("aria-current", "page")
      else link.removeAttribute("aria-current")
    })
  }

  #show(template) {
    this.frameTarget.replaceChildren(template.content.cloneNode(true))
    this.syncBackground()
  }
}
