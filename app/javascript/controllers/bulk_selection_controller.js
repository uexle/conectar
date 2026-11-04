import { Controller } from "@hotwired/stimulus"

// The rows selected in a DataGrid and the BulkBar that acts on them. A click on a row's box selects
// it, Shift+click the range from the last box clicked, the header's box the whole page. The bar
// shows while something is selected and its forms carry `ids[]`. Esc (outside an editor, menu or
// dialog) and the bar's ✕ clear it; so does a bulk action that succeeds. The selection is the
// page's: another page or query renders a new grid. A refresh by morph keeps the rows still there.
export default class extends Controller {
  static targets = ["box", "all", "bar", "count", "status", "ids", "dialog", "field", "error"]
  static values = { one: String, other: String }
  #ids = new Set()
  #anchor = null

  boxTargetConnected() {
    this.#render()
  }

  // Idiomorph brings back the server's unchecked boxes: the selection goes back on the rows still
  // on the page and lets go of the others.
  restore() {
    const present = new Set(this.boxTargets.map((box) => box.value))
    this.#ids.forEach((id) => { if (!present.has(id)) this.#ids.delete(id) })
    this.#render()
  }

  pick(event) {
    const box = event.currentTarget
    const boxes = this.boxTargets
    const anchor = this.#anchor && boxes.indexOf(this.#anchor)
    if (event.shiftKey && anchor !== null && anchor >= 0) {
      const index = boxes.indexOf(box)
      boxes.slice(Math.min(anchor, index), Math.max(anchor, index) + 1).forEach((each) => this.#set(each, box.checked))
    } else {
      this.#set(box, box.checked)
    }
    this.#anchor = box
    this.#render()
  }

  all(event) {
    this.boxTargets.forEach((box) => this.#set(box, event.currentTarget.checked))
    this.#render()
  }

  clear() {
    this.#ids.clear()
    this.#anchor = null
    this.#render()
  }

  escape(event) {
    if (event.key !== "Escape" || event.defaultPrevented || this.#ids.size === 0) return
    if (event.target.closest?.("dialog, [popover], input:not([type=checkbox]), select, textarea")) return

    // Before the record panel's Esc, which then leaves the panel open.
    event.preventDefault()
    const focused = this.element.contains(document.activeElement)
    this.clear()
    if (focused || document.activeElement === document.body) this.element.querySelector("[data-data-grid-target~=cell][tabindex='0']")?.focus()
  }

  // The dialog's title counts the records: "Edit 2 records".
  edit() {
    if (this.hasErrorTarget) this.errorTarget.textContent = ""
    const { titleOne, titleOther } = this.dialogTarget.dataset
    const title = this.dialogTarget.querySelector("dialog h2")
    if (title && titleOne && titleOther) title.textContent = this.#plural(this.#ids.size, titleOne, titleOther)
    this.#dialog()?.open()
  }

  // The column chosen in the dialog: only its value is enabled, so only its value is sent.
  field(event) {
    this.fieldTargets.forEach((fieldset) => {
      const chosen = fieldset.dataset.column === event.currentTarget.value
      fieldset.hidden = !chosen
      fieldset.disabled = !chosen
    })
  }

  // A bulk action that succeeded redirects to the list: the dialog closes and the selection ends.
  submitted(event) {
    if (!event.detail.success) return

    this.#dialog()?.close()
    this.clear()
  }

  #set(box, checked) {
    if (checked) this.#ids.add(box.value)
    else this.#ids.delete(box.value)
  }

  #render() {
    const count = this.#ids.size

    this.boxTargets.forEach((box) => {
      box.checked = this.#ids.has(box.value)
      box.closest("tr")?.toggleAttribute("data-selected", box.checked)
    })
    if (this.hasAllTarget) {
      this.allTarget.checked = count > 0 && count === this.boxTargets.length
      this.allTarget.indeterminate = count > 0 && count < this.boxTargets.length
    }
    this.element.toggleAttribute("data-selecting", count > 0)
    if (this.hasBarTarget) this.barTarget.hidden = count === 0
    if (this.hasCountTarget) this.#count(this.countTarget, count)
    if (this.hasStatusTarget) this.statusTarget.textContent = count > 0 ? this.#label(count) : ""
    this.idsTargets.forEach((container) => {
      container.replaceChildren(...Array.from(this.#ids, (id) => Object.assign(document.createElement("input"), { type: "hidden", name: "ids[]", value: id })))
    })
  }

  // "2 selected", the number in bold.
  #count(element, count) {
    const [before, after = ""] = this.#label(count).split(String(count))
    const strong = document.createElement("strong")
    strong.textContent = count
    element.replaceChildren(before, strong, after)
  }

  #label(count) {
    return this.#plural(count, this.oneValue, this.otherValue)
  }

  #plural(count, one, other) {
    return (count === 1 ? one : other).replace("%{count}", count)
  }

  #dialog() {
    return this.hasDialogTarget ? this.application.getControllerForElementAndIdentifier(this.dialogTarget, "ui--dialog") : null
  }
}
