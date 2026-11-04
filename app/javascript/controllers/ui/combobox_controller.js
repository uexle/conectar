import { Controller } from "@hotwired/stimulus"

const MAX_OPTIONS = 200
const plain = (text) => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase()

// A combobox that picks one or many values. The options are the `[role=option]` elements of the
// listbox (filtered here) or of the HTML that `src` answers to `?q=` (and `exclude_ids[]=`, when
// multiple). The visible input has no name; hidden inputs carry the chosen values. Texts arrive as
// values from the server. `state` and `open` can come in the first HTML so the catalog shows them.
export default class extends Controller {
  static targets = [ "input", "box", "values", "value", "chip", "chipTemplate", "popup", "listbox", "message", "status", "caret", "spinner" ]
  static values = {
    src: String,
    multiple: Boolean,
    state: { type: String, default: "idle" },
    open: Boolean,
    debounce: { type: Number, default: 200 },
    empty: String,
    loading: String,
    error: String,
    remove: String,
    countOne: String,
    countOther: String
  }
  #timer = null
  #abort = null
  #dirty = false
  #selectedLabel = ""

  connect() {
    if (!this.multipleValue) this.#selectedLabel = this.inputTarget.value
    if (this.openValue && this.hasSrcValue && this.stateValue === "idle" && this.#options.length === 0) this.#fetch("")
  }

  disconnect() {
    clearTimeout(this.#timer)
    this.#abort?.abort()
  }

  // Actions
  open(event) {
    if (this.inputTarget.disabled) return
    if (event?.type === "focus" && !this.multipleValue) this.inputTarget.select()
    if (this.openValue) return

    this.#dirty = false
    this.openValue = true
    this.#refresh()
  }

  search() {
    this.#dirty = true
    if (!this.openValue) this.openValue = true
    clearTimeout(this.#timer)
    if (this.hasSrcValue) this.#timer = setTimeout(() => this.#refresh(), this.debounceValue)
    else this.#refresh()
  }

  keydown(event) {
    switch (event.key) {
      case "ArrowDown":
      case "ArrowUp":
        event.preventDefault()
        if (!this.openValue) this.open()
        else this.#move(event.key === "ArrowDown" ? 1 : -1)
        break
      case "Enter":
        if (!this.openValue) break
        event.preventDefault()
        if (this.#active) this.#select(this.#active)
        break
      case "Escape":
        if (this.openValue) {
          event.preventDefault()
          event.stopPropagation()
        }
        this.#close()
        break
      case "Backspace":
        if (this.multipleValue && this.inputTarget.value === "" && this.chipTargets.length > 0) {
          this.#removeValue(this.chipTargets.at(-1).dataset.value)
        }
        break
    }
  }

  choose(event) {
    const node = event.target.closest("[role='option']")
    if (node) this.#select(node)
  }

  hover(event) {
    const node = event.target.closest("[role='option']")
    if (node && node !== this.#active) this.#setActive(node)
  }

  // Pressing on the list must not take the focus from the input.
  keepFocus(event) {
    event.preventDefault()
  }

  focus(event) {
    if (event.target.closest("a, button")) return
    this.inputTarget.focus()
  }

  remove(event) {
    // Stimulus turns "1" into the number 1.
    this.#removeValue(String(event.params.value))
    this.inputTarget.focus()
  }

  // A click anywhere else closes the list, even when the field never had the focus.
  outside(event) {
    // The path, not the target: a chip's remove button is already gone from the page by now.
    if (this.openValue && !event.composedPath().includes(this.element)) this.#close()
  }

  leave(event) {
    if (this.element.contains(event.relatedTarget)) return

    this.#close()
  }

  // Values
  openValueChanged() {
    this.#syncPopup()
  }

  stateValueChanged() {
    const state = this.stateValue
    const loading = state === "loading"
    this.caretTarget.classList.toggle("hidden", loading)
    this.spinnerTarget.classList.toggle("hidden", !loading)
    this.boxTarget.setAttribute("aria-busy", String(loading))

    const text = { empty: this.emptyValue, loading: this.loadingValue, error: this.errorValue }[state] || ""
    this.messageTarget.textContent = text
    if (state === "error") this.messageTarget.setAttribute("role", "alert")
    else this.messageTarget.removeAttribute("role")
    if (text) this.#announce(text)
    this.#syncPopup()
  }

  // Private
  get #options() {
    return Array.from(this.listboxTarget.querySelectorAll("[role='option']"))
  }

  get #visible() {
    return this.#options.filter((node) => !node.hidden)
  }

  get #active() {
    return this.listboxTarget.querySelector("[data-active]")
  }

  get #chosen() {
    return this.valueTargets.map((input) => input.value).filter(Boolean)
  }

  get #query() {
    return this.#dirty ? this.inputTarget.value.trim() : ""
  }

  #refresh() {
    if (this.hasSrcValue) this.#fetch(this.#query)
    else this.#filter(this.#query)
  }

  #filter(query) {
    const needle = plain(query)
    const chosen = this.multipleValue ? this.#chosen : []
    this.#options.forEach((node) => {
      node.hidden = chosen.includes(node.dataset.value) || (needle !== "" && !plain(node.textContent).includes(needle))
    })
    this.#settle()
  }

  async #fetch(query) {
    clearTimeout(this.#timer)
    this.#abort?.abort()
    const abort = (this.#abort = new AbortController())
    this.stateValue = "loading"

    try {
      const url = new URL(this.srcValue, window.location.href)
      url.searchParams.set("q", query)
      if (this.multipleValue) this.#chosen.forEach((value) => url.searchParams.append("exclude_ids[]", value))

      const response = await fetch(url, { headers: { Accept: "text/html" }, credentials: "same-origin", signal: abort.signal })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const doc = new DOMParser().parseFromString(await response.text(), "text/html")
      const nodes = Array.from(doc.querySelectorAll("[role='option']")).slice(0, MAX_OPTIONS)
      this.listboxTarget.replaceChildren(...nodes.map((node) => document.importNode(node, true)))
      this.#settle()
    } catch (error) {
      if (error.name === "AbortError") return

      this.listboxTarget.replaceChildren()
      this.stateValue = "error"
    }
  }

  // After the options changed: ids, selection marks, the active one and the idle/empty state.
  #settle() {
    const chosen = this.#chosen
    this.#options.forEach((node, index) => {
      if (!node.id) node.id = `${this.listboxTarget.id}-option-${index}`
      // A chosen value never shows up again in multiple mode, even if the server did not exclude it.
      if (this.multipleValue && chosen.includes(node.dataset.value)) node.hidden = true
      node.setAttribute("aria-selected", String(chosen.includes(node.dataset.value)))
    })
    const visible = this.#visible
    this.#setActive(visible.find((node) => node.getAttribute("aria-selected") === "true" && !this.multipleValue) || visible[0] || null)
    this.stateValue = visible.length === 0 ? "empty" : "idle"
    if (visible.length > 0) this.#announce(this.#count(visible.length))
    this.#syncPopup()
  }

  #setActive(node) {
    this.#active?.removeAttribute("data-active")
    if (node) {
      node.setAttribute("data-active", "")
      this.inputTarget.setAttribute("aria-activedescendant", node.id)
      node.scrollIntoView({ block: "nearest" })
    } else {
      this.inputTarget.removeAttribute("aria-activedescendant")
    }
  }

  #move(delta) {
    const visible = this.#visible
    if (visible.length === 0) return

    const index = visible.indexOf(this.#active)
    const next = index === -1 ? (delta > 0 ? 0 : visible.length - 1) : (index + delta + visible.length) % visible.length
    this.#setActive(visible[next])
  }

  #select(node) {
    const value = node.dataset.value
    const label = node.textContent.trim()

    if (this.multipleValue) {
      if (this.#chosen.includes(value)) return

      this.#addChip(label, value)
      this.inputTarget.value = ""
      this.#dirty = false
      this.#changed()
      this.#refresh()
      return
    }

    const hidden = this.valueTargets[0]
    const before = hidden.value
    hidden.value = value
    this.#selectedLabel = label
    this.inputTarget.value = label
    this.#dirty = false
    if (before !== value) this.#changed()
    this.#close()
  }

  #addChip(label, value) {
    const chip = this.chipTemplateTarget.content.firstElementChild.cloneNode(true)
    chip.dataset.value = value
    chip.querySelector("[data-chip-label]").textContent = label
    const button = chip.querySelector("button")
    button.setAttribute("aria-label", this.removeValue.replace("%{name}", label))
    button.setAttribute("data-ui--combobox-value-param", value)
    // Before the input's wrapper, in the box, so the chips wrap and the caret stays with the input.
    this.inputTarget.parentElement.before(chip)

    const hidden = document.createElement("input")
    hidden.type = "hidden"
    hidden.name = this.valueTargets[0].name
    hidden.value = value
    hidden.setAttribute("data-ui--combobox-target", "value")
    this.valuesTarget.append(hidden)
  }

  #removeValue(value) {
    this.chipTargets.find((chip) => chip.dataset.value === value)?.remove()
    this.valueTargets.find((input) => input.value === value)?.remove()
    this.#changed()
    if (this.openValue) this.#refresh()
  }

  #close() {
    clearTimeout(this.#timer)
    this.#abort?.abort()
    if (this.stateValue === "loading") this.stateValue = "idle"
    this.openValue = false
    this.#reconcile()
  }

  // No free text: the field goes back to the chosen label, or empties the choice when it was cleared.
  #reconcile() {
    this.#dirty = false
    if (this.multipleValue) {
      this.inputTarget.value = ""
      return
    }

    const hidden = this.valueTargets[0]
    if (this.inputTarget.value.trim() === "") {
      this.#selectedLabel = ""
      if (hidden.value !== "") {
        hidden.value = ""
        this.#changed()
      }
    }
    this.inputTarget.value = this.#selectedLabel
  }

  #syncPopup() {
    if (!this.hasPopupTarget) return

    const state = this.stateValue
    const visible = this.#visible.length > 0
    const showList = visible && state !== "empty" && state !== "error"
    const showMessage = state === "empty" || state === "error" || (state === "loading" && !visible)
    this.listboxTarget.hidden = !showList
    this.messageTarget.hidden = !showMessage
    const shown = this.openValue && (showList || showMessage)
    this.popupTarget.hidden = !shown
    this.inputTarget.setAttribute("aria-expanded", String(shown))
  }

  #changed() {
    this.valueTargets[0]?.dispatchEvent(new Event("change", { bubbles: true }))
  }

  #announce(text) {
    this.statusTarget.textContent = text
  }

  #count(total) {
    return (total === 1 ? this.countOneValue : this.countOtherValue).replace("%{count}", String(total))
  }
}
