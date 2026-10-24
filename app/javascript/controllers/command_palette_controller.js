import { Controller } from "@hotwired/stimulus"

const MIN_QUERY = 2
const DEBOUNCE = 200

const normalize = (text) => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase()

// The ⌘ K / Ctrl+K palette on the shell root (the sidebar buttons anywhere inside open it). Go to rows
// come rendered; Records are fetched as HTML while the person types; Actions are read from the page
// each time it opens: any visible, enabled `[data-command]` element, which Enter clicks.
export default class extends Controller {
  static targets = [ "dialog", "input", "list", "group", "recordsGroup", "recordsBody", "recordsNote", "actionsBody", "actionTemplate", "empty", "status" ]

  #rows = []
  #active = null
  #timer = null
  #request = null
  #loading = false
  #sources = []

  connect() {
    for (const row of this.listTarget.querySelectorAll("[data-search]")) row.dataset.search = normalize(row.dataset.search)
  }

  disconnect() {
    this.#cancel()
    if (this.hasDialogTarget && this.dialogTarget.open) this.dialogTarget.close()
  }

  shortcut(event) {
    if (!(event.metaKey || event.ctrlKey) || event.altKey || event.shiftKey || event.key.toLowerCase() !== "k") return

    event.preventDefault()
    if (this.dialogTarget.open) this.dialogTarget.close()
    else this.open()
  }

  open() {
    if (this.dialogTarget.open) return

    this.inputTarget.value = ""
    this.#clearRecords()
    this.#loadActions()
    this.dialogTarget.showModal()
    this.inputTarget.focus()
    this.#active = null
    this.#filter()
  }

  closed() {
    this.#cancel()
  }

  backdrop(event) {
    if (event.target === this.dialogTarget) this.dialogTarget.close()
  }

  search() {
    this.#filter()
    this.#cancel()
    this.#clearRecords()

    const query = this.inputTarget.value.trim()
    if (!this.dialogTarget.dataset.recordsUrl || query.length < MIN_QUERY) return

    this.#loading = true
    this.#note(this.dialogTarget.dataset.loading)
    this.#timer = setTimeout(() => this.#fetchRecords(query), DEBOUNCE)
  }

  keydown(event) {
    if (event.isComposing) return

    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault()
      this.#move(event.key === "ArrowDown" ? 1 : -1)
    } else if (event.key === "Enter" && this.#active) {
      event.preventDefault()
      this.#active.click()
    }
  }

  hover(event) {
    const row = event.target.closest("[role=option]")
    if (row && row !== this.#active) this.#activate(row)
  }

  activate(event) {
    const row = event.target.closest("[role=option]")
    if (!row) return

    const source = row.dataset.source === undefined ? null : this.#sources[Number(row.dataset.source)]

    // The drawer of the narrow screens is a dialog too: what is open closes before the row acts, except
    // the dialog an action lives in, which the person is working in.
    for (const dialog of this.element.querySelectorAll("dialog[open]")) {
      if (!source || !dialog.contains(source)) dialog.close()
    }

    if (row.dataset.source !== undefined) {
      event.preventDefault()
      source?.click()
    }
  }

  async #fetchRecords(query) {
    const controller = this.#request = new AbortController()
    const url = new URL(this.dialogTarget.dataset.recordsUrl, window.location.origin)
    url.searchParams.set("q", query)

    try {
      const response = await fetch(url, { headers: { Accept: "text/html" }, credentials: "same-origin", signal: controller.signal })
      // A session that ended answers with the login page after a redirect: never show that as results.
      if (!response.ok || response.redirected) throw new Error(`records ${response.status}`)

      const doc = new DOMParser().parseFromString(await response.text(), "text/html")
      if (controller.signal.aborted) return

      this.recordsBodyTarget.replaceChildren(...doc.body.children)
      this.#note(null)
    } catch (error) {
      if (controller.signal.aborted) return

      this.#note(this.dialogTarget.dataset.error)
    } finally {
      if (this.#request === controller) {
        this.#loading = false
        this.#request = null
        this.#filter()
      }
    }
  }

  #cancel() {
    clearTimeout(this.#timer)
    this.#request?.abort()
    this.#request = null
    this.#loading = false
  }

  #clearRecords() {
    if (!this.hasRecordsGroupTarget) return

    this.recordsBodyTarget.replaceChildren()
    this.#note(null)
  }

  #note(text) {
    if (!this.hasRecordsNoteTarget) return

    this.recordsNoteTarget.textContent = text || ""
    this.recordsNoteTarget.hidden = !text
    this.#filter()
  }

  #loadActions() {
    this.actionsBodyTarget.replaceChildren()
    this.#sources = []

    for (const element of document.querySelectorAll("[data-command]")) {
      if (element.disabled || element.getAttribute("aria-disabled") === "true" || element.closest("[hidden], [inert], dialog:not([open])")) continue
      if (element.checkVisibility && !element.checkVisibility()) continue

      const row = this.actionTemplateTarget.content.firstElementChild.cloneNode(true)
      row.id = `${this.dialogTarget.id}-action-${this.#sources.length}`
      row.dataset.source = this.#sources.length
      row.dataset.search = normalize(`${element.dataset.command} ${element.dataset.commandKeywords || ""}`)
      row.querySelector("[data-label]").textContent = element.dataset.command
      const icon = element.dataset.commandIcon && this.#svg(element.dataset.commandIcon)
      if (icon) row.querySelector("[data-icon]").replaceChildren(icon)
      const shortcut = row.querySelector("[data-shortcut]")
      if (element.dataset.commandShortcut) {
        shortcut.textContent = element.dataset.commandShortcut
        shortcut.hidden = false
      }
      this.actionsBodyTarget.append(row)
      this.#sources.push(element)
    }
  }

  // The icon of an action arrives as the markup ChromeHelper#command_attributes rendered for it.
  #svg(markup) {
    const template = document.createElement("template")
    template.innerHTML = markup
    const svg = template.content.firstElementChild
    return svg instanceof SVGSVGElement ? svg : null
  }

  // Go to and Actions filter here, on every word of the query; Records are whatever the server sent.
  #filter() {
    const words = normalize(this.inputTarget.value).split(/\s+/).filter(Boolean)
    for (const row of this.listTarget.querySelectorAll("[data-search]")) {
      row.hidden = !words.every((word) => row.dataset.search.includes(word))
    }
    for (const group of this.groupTargets) {
      const notice = this.hasRecordsNoteTarget && group.contains(this.recordsNoteTarget) && !this.recordsNoteTarget.hidden
      group.hidden = !notice && !group.querySelector("[role=option]:not([hidden])")
    }

    this.#rows = [ ...this.listTarget.querySelectorAll("[role=option]") ].filter((row) => !row.hidden && !row.closest("[hidden]"))
    this.#activate(this.#rows.includes(this.#active) ? this.#active : this.#rows[0] || null)
    this.emptyTarget.hidden = this.#rows.length > 0 || this.#loading || this.#recordsNoteShown()
    this.#announce()
  }

  #recordsNoteShown() {
    return this.hasRecordsNoteTarget && !this.recordsNoteTarget.hidden
  }

  #activate(row) {
    this.#active?.removeAttribute("aria-selected")
    this.#active = row
    if (row) {
      row.setAttribute("aria-selected", "true")
      this.inputTarget.setAttribute("aria-activedescendant", row.id)
      row.scrollIntoView({ block: "nearest" })
    } else {
      this.inputTarget.removeAttribute("aria-activedescendant")
    }
  }

  #move(step) {
    if (this.#rows.length === 0) return

    const index = this.#rows.indexOf(this.#active)
    this.#activate(this.#rows[(index + step + this.#rows.length) % this.#rows.length])
  }

  #announce() {
    const dataset = this.dialogTarget.dataset
    const count = this.#rows.length
    this.statusTarget.textContent = this.#loading ? dataset.loading : (count === 0 ? dataset.empty : (count === 1 ? dataset.countOne : dataset.countOther).replace("%{count}", count))
  }
}
