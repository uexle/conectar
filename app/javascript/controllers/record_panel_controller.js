import { Controller } from "@hotwired/stimulus"
import { OverlayFocus } from "overlay_focus"

// The record panel beside the grid (RecordPanel in the record_panel frame). ↑/↓ open the next or
// previous row of the grid and Esc closes, unless the person is typing. When the panel shows
// something else the focus goes to it (the first field with an error, the first field of a new
// record, else the title) and the row is marked; when it closes the focus goes back to the row.
// While the frame loads it shows a skeleton, and an error with "Try again" when the request fails.
// Opening from the page slides the panel in (data-opening, only for that transition); a page that
// arrives with the panel open shows it in place. Closing slides the panel out before the frame empties. After Back/Forward the panel follows the address. ⌘/Ctrl+Enter submits the form; in a new
// record's form it also asks for an empty form again.
export default class extends Controller {
  static targets = ["frame", "panel", "title", "close", "continue", "skeleton", "historySkeleton", "body", "error"]
  #key = null
  #submitting = false
  #recordId = null
  #overlay = new OverlayFocus()

  connect() {
    this.#key = this.#panelKey
    this.#recordId = this.#panelRecordId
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
    this.restorePanel()
  }

  // A floating panel yields while keyboard focus is on a control completely behind it.
  // Its address and any unsaved form stay in place when focus returns.
  revealFocus(event) {
    const target = event.target
    if (!this.hasPanelTarget) return
    if (!target.matches(":focus-visible") || target.closest("dialog[open], [popover]:popover-open")) return
    if (this.frameTarget.contains(target) || getComputedStyle(this.frameTarget).position !== "absolute") return

    const control = target.getBoundingClientRect()
    const panel = this.frameTarget.getBoundingClientRect()
    if (control.left < panel.left || control.right > panel.right || control.top < panel.top || control.bottom > panel.bottom) return

    this.frameTarget.setAttribute("data-reveal-background-focus", "")
  }

  restorePanel() {
    if (this.hasFrameTarget) this.frameTarget.removeAttribute("data-reveal-background-focus")
  }

  navigate(event) {
    if (!this.hasPanelTarget || event.defaultPrevented) return
    if (event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
    if (this.#typing(event.target) || document.querySelector("dialog[open]")) return

    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      const rows = this.#rows
      const index = rows.findIndex((row) => row.dataset.recordId === this.#panelRecordId)
      if (index === -1) return

      event.preventDefault()
      rows[index + (event.key === "ArrowDown" ? 1 : -1)]?.querySelector("a[data-turbo-frame]")?.click()
    } else if (event.key === "Escape" && this.hasCloseTarget) {
      event.preventDefault()
      this.closeTarget.click()
    }
  }

  // Someone else's write refreshes the page by morph: a form open in the panel keeps what was typed.
  // The panel's own submit lands by morph too (same URL), and that one takes the server's answer.
  keep(event) {
    if (this.#submitting || event.target !== this.frameTarget) return
    if (this.frameTarget.querySelector("form :is(input:not([type=hidden]), textarea, select)")) event.preventDefault()
  }

  submitting() {
    this.#submitting = true
  }

  // A frame answer without a panel closes it: the frame transitions out (data-closing) and only then
  // takes the empty answer.
  leave(event) {
    if (event.target !== this.frameTarget || !this.hasPanelTarget || event.detail.newFrame.childElementCount > 0) return
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    event.preventDefault()
    const frame = this.frameTarget
    const ended = (end) => { if (end.target === frame) resume() }
    const resume = () => {
      frame.removeEventListener("transitionend", ended)
      clearTimeout(timer)
      event.detail.resume()
    }
    frame.addEventListener("transitionend", ended)
    const timer = setTimeout(resume, 300)
    frame.dataset.closing = ""
  }

  settle() {
    this.#submitting = false
    delete this.frameTarget.dataset.closing
    this.syncBackground()
    this.#markRow()
    const key = this.#panelKey
    if (key === this.#key) return

    const closed = this.#recordId
    this.#key = key
    this.#recordId = this.#panelRecordId
    if (!this.hasPanelTarget) {
      if (closed) this.#rows.find((row) => row.dataset.recordId === closed)?.querySelector("a")?.focus()
      return
    }

    const field = this.panelTarget.querySelector("[aria-invalid=true], [autofocus]")
    ;(field || (this.hasTitleTarget ? this.titleTarget : null))?.focus()
  }

  // A restored page (Back, Forward) can bring a snapshot whose panel is not the one of its address.
  // The address wins: no record closes the panel, another record loads it.
  sync() {
    const wanted = new URL(window.location.href).searchParams.get("record")
    if (!wanted) {
      if (this.frameTarget.childElementCount > 0) this.frameTarget.replaceChildren()
      this.settle()
      return
    }

    const shown = this.hasPanelTarget ? this.panelTarget.dataset.recordId || (this.#panelKey.startsWith("new") ? "new" : null) : ""
    if (shown !== null && shown !== wanted) {
      // The frame keeps the "advance" of the last row clicked: this load follows the address, so it
      // must not push it again (Back would land on the same record).
      this.frameTarget.delegate.proposeVisitIfNavigatedWithAction(this.frameTarget, null)
      this.frameTarget.src = window.location.href
    } else this.settle()
  }

  // A record that opens gets the whole skeleton; the History tab of the record shown keeps its frame
  // (header, title, tabs) and gets the events' skeleton in the body.
  loading(event) {
    if (event.target !== this.frameTarget) return
    const history = this.#historyRequest(event)
    if (this.hasPanelTarget && !this.frameTarget.querySelector("[role=alert]")) {
      if (history && this.hasBodyTarget) {
        this.bodyTarget.setAttribute("aria-busy", "true")
        this.bodyTarget.replaceChildren(this.historySkeletonTarget.content.cloneNode(true))
      }
      return
    }

    if (this.frameTarget.childElementCount === 0) this.#opening()
    this.#show(this.skeletonTarget)
    const body = history && this.frameTarget.querySelector("[data-skeleton-body]")
    if (body) body.replaceChildren(this.historySkeletonTarget.content.cloneNode(true))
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
    for (const name of ["record", "edit", "tab"]) url.searchParams.delete(name)
    Turbo.visit(url.toString(), { action: "replace" })
  }

  shortcut(event) {
    if (event.defaultPrevented || event.isComposing || event.altKey || event.shiftKey || !(event.metaKey || event.ctrlKey)) return
    if (document.querySelector("dialog[open], [popover]:popover-open")) return

    const enter = event.key === "Enter"
    if (!enter && event.key.toLowerCase() !== "s") return

    event.preventDefault()
    const form = event.currentTarget
    const submitter = form.querySelector("button[type=submit]:enabled")
    if (event.repeat || !submitter) return

    if (this.hasContinueTarget) this.continueTarget.value = enter ? "1" : ""
    if (enter) form.requestSubmit()
    else form.requestSubmit(submitter)
  }

  #historyRequest(event) {
    const url = event.detail?.url
    if (!url) return false

    const params = new URL(url, window.location.href).searchParams
    if (params.get("tab") !== "history" || params.get("edit")) return false
    return !this.hasPanelTarget || params.get("record") === this.panelTarget.dataset.recordId
  }

  get #panelKey() {
    return this.hasPanelTarget ? this.panelTarget.dataset.key : null
  }

  get #panelRecordId() {
    return this.hasPanelTarget ? this.panelTarget.dataset.recordId || null : null
  }

  get #rows() {
    return Array.from(document.querySelectorAll("tr[data-record-id], article[data-record-id], li[data-record-id]"))
  }

  #markRow() {
    const id = this.#panelRecordId
    this.#rows.forEach((row) => {
      if (id && row.dataset.recordId === id) row.setAttribute("aria-current", "true")
      else row.removeAttribute("aria-current")
    })
  }

  // Marks the frame for the slide in and unmarks it once it ends, so a cached snapshot of the page
  // (Back, the preview of a visit) never carries it.
  #opening() {
    const frame = this.frameTarget
    frame.dataset.opening = ""
    const done = () => {
      frame.removeEventListener("transitionend", ended)
      clearTimeout(timer)
      delete frame.dataset.opening
    }
    const ended = (end) => { if (end.target === frame) done() }
    frame.addEventListener("transitionend", ended)
    const timer = setTimeout(done, 400)
  }

  #show(template) {
    this.frameTarget.replaceChildren(template.content.cloneNode(true))
    this.syncBackground()
  }

  #typing(element) {
    return element.isContentEditable || element.closest("input, textarea, select") !== null
  }
}
