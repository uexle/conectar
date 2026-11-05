import { Controller } from "@hotwired/stimulus"

// The record panel beside the grid (RecordPanel in the record_panel frame). ↑/↓ open the next or
// previous row of the grid and Esc closes, unless the person is typing. When the panel shows
// something else the focus goes to it (the first field with an error, the first field of a new
// record, else the title) and the row is marked; when it closes the focus goes back to the row.
// While the frame loads it shows a skeleton, and an error with "Try again" when the request fails.
// Opening from the page slides the panel in (data-opening, only for that transition); a page that
// arrives with the panel open shows it in place. Closing slides the panel out before the frame empties. After Back/Forward the panel follows the address. ⌘/Ctrl+Enter submits the form; in a new
// record's form it also asks for an empty form again.
export default class extends Controller {
  static targets = ["frame", "panel", "title", "close", "continue", "skeleton", "error"]
  #key = null
  #submitting = false
  #recordId = null

  connect() {
    this.#key = this.#panelKey
    this.#recordId = this.#panelRecordId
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

  loading(event) {
    if (event.target !== this.frameTarget) return
    if (this.hasPanelTarget && !this.frameTarget.querySelector("[role=alert]")) return

    if (this.frameTarget.childElementCount === 0) this.#opening()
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
    for (const name of ["record", "edit", "tab"]) url.searchParams.delete(name)
    Turbo.visit(url.toString(), { action: "replace" })
  }

  shortcut(event) {
    if (event.key !== "Enter" || !(event.metaKey || event.ctrlKey)) return

    event.preventDefault()
    if (this.hasContinueTarget) this.continueTarget.value = "1"
    event.currentTarget.requestSubmit()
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
  }

  #typing(element) {
    return element.isContentEditable || element.closest("input, textarea, select") !== null
  }
}
