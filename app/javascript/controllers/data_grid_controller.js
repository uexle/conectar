import { Controller } from "@hotwired/stimulus"

// The keyboard and the edits in place of a DataGrid (DataGrid::Cell says what each cell does in
// data-editor). One cell is in the tab order; the arrows, Home and End move it, a click selects.
// Enter or a double click opens the record (first column), the cell's editor (inline: the form in
// its <template>), toggles a yes/no (boolean, also Space or a click on the value) or opens the record
// panel (panel), or toggles the row's box (select, also Space). In the editor Enter saves and stays, Tab and Shift+Tab save and move, Esc cancels and
// leaving the cell saves; an unchanged value sends nothing. The new value shows at once and the
// server answers with the cell alone (a failed save brings the form back with the message); a request
// that fails puts the old value back with a toast.
export default class extends Controller {
  static targets = ["cell", "failed"]
  static values = { frame: String }
  #selected = null
  #editing = null
  #refocus = null
  #pending = null
  #before = new Map()

  cellTargetConnected(cell) {
    if (cell.tabIndex === 0) this.#selected ??= cell.dataset.cell
    else if (cell.dataset.cell === this.#selected) cell.tabIndex = 0

    const refocus = cell.dataset.cell === this.#refocus
    if (refocus) this.#refocus = null
    const invalid = cell.querySelector("form [aria-invalid=true]")
    if (!invalid) this.#before.delete(cell.dataset.cell)
    if (cell.dataset.cell === this.#pending) {
      this.#pending = null
      return this.#activate(cell)
    }
    if (!refocus) return

    // After the stream: Turbo then gives the focus back to the element of the same id (the cell).
    if (invalid) {
      requestAnimationFrame(() => {
        invalid.focus()
        invalid.select?.()
      })
    } else {
      cell.focus()
    }
  }

  // A refresh by morph (after a save in the panel) brings the server's tab order back.
  resync() {
    const selected = this.#selected && this.#find(this.#selected)
    if (!selected) return

    this.cellTargets.forEach((cell) => { cell.tabIndex = cell === selected ? 0 : -1 })
  }

  // Someone else's write refreshes the page by morph: a cell being edited or saved stays as it is.
  keep(event) {
    const cell = event.target
    if (!this.cellTargets.includes(cell)) return
    if (cell === this.#editing?.cell || cell.dataset.busy !== undefined) event.preventDefault()
  }

  // The focus entering a cell selects it; entering a form the server left open (a failed save) edits it.
  track(event) {
    const cell = this.#cellOf(event.target)
    if (!cell) return

    this.#select(cell, false)
    const form = event.target.closest("form")
    if (form && !this.#editing && cell.contains(form)) this.#editing = { cell, form, snapshot: this.#before.get(cell.dataset.cell)?.snapshot }
  }

  key(event) {
    if (this.#editing && this.#editing.form.contains(event.target)) return this.#editorKey(event)

    const cell = this.#cellOf(event.target)
    if (!cell || event.metaKey || event.ctrlKey || event.altKey) return

    const moves = { ArrowUp: [-1, 0], ArrowDown: [1, 0], ArrowLeft: [0, -1], ArrowRight: [0, 1] }
    if (moves[event.key]) {
      event.preventDefault()
      this.#move(cell, ...moves[event.key])
    } else if (event.key === "Home" || event.key === "End") {
      event.preventDefault()
      const cells = this.#rowCells(cell)
      this.#select(event.key === "Home" ? cells[0] : cells[cells.length - 1])
    } else if (event.key === "Enter") {
      event.preventDefault()
      this.#activate(cell)
    } else if (event.key === " " && cell.dataset.editor === "boolean") {
      event.preventDefault()
      this.#toggle(cell)
    } else if (event.key === " " && cell.dataset.editor === "select" && event.target === cell) {
      // On the box itself Space is the browser's.
      event.preventDefault()
      this.#activate(cell)
    }
  }

  open(event) {
    const cell = this.#cellOf(event.target)
    if (!cell || event.target.closest("a, form, input, [data-toggle]")) return

    this.#activate(cell)
  }

  // A click on the value of a yes/no toggles it; the second click of a double click does not.
  click(event) {
    const cell = this.#cellOf(event.target)
    if (cell && event.detail === 1 && event.target.closest("[data-toggle]")) this.#toggle(cell)
  }

  leave(event) {
    if (!this.#editing || !this.#editing.form.contains(event.target)) return
    if (this.#editing.form.contains(event.relatedTarget) || event.relatedTarget === this.#editing.cell) return
    // The window lost the focus (another tab or app): the editor stays open.
    if (document.activeElement === event.target) return

    this.#save({ focus: false })
  }

  // A failed answer that is not the cell (an error page) would replace the page: the old value comes
  // back instead. The cell itself (200 or 422) is a Turbo Stream that Turbo renders.
  answered(event) {
    const cell = this.#cellOf(event.target)
    const { response } = event.detail.fetchResponse
    if (!cell || response.ok || response.headers.get("Content-Type")?.startsWith("text/vnd.turbo-stream.html")) return

    event.preventDefault()
    this.#restore(cell.dataset.cell, cell.contains(document.activeElement))
    this.#toast()
  }

  failed(event) {
    const cell = this.#cellOf(event.target)
    if (!cell) return

    this.#restore(cell.dataset.cell, cell.contains(document.activeElement))
    this.#toast()
  }

  #editorKey(event) {
    if (event.key === "Enter") {
      event.preventDefault()
      this.#save({ focus: true })
    } else if (event.key === "Escape") {
      event.preventDefault()
      this.#cancel()
    } else if (event.key === "Tab") {
      event.preventDefault()
      const { cell } = this.#editing
      this.#save({ focus: false })
      this.#move(cell, 0, event.shiftKey ? -1 : 1, true)
    }
  }

  // A cell still saving opens (or toggles) when its answer arrives, from the value saved.
  #activate(cell) {
    if (cell.dataset.busy !== undefined) {
      this.#pending = cell.dataset.cell
      return
    }

    switch (cell.dataset.editor) {
      case "open": cell.querySelector("a")?.click(); break
      case "boolean": this.#toggle(cell); break
      case "inline": this.#edit(cell); break
      case "panel": this.#openPanel(cell.dataset.openUrl); break
      case "select": cell.querySelector("input[type=checkbox]")?.click(); break
    }
  }

  #edit(cell) {
    if (this.#editing?.cell === cell) return
    if (this.#editing) this.#save({ focus: false })

    let form = cell.querySelector(":scope > form")
    if (!form) {
      this.#before.set(cell.dataset.cell, { html: cell.outerHTML })
      form = cell.querySelector("template").content.firstElementChild.cloneNode(true)
      cell.append(form)
      cell.querySelector("[data-display]").classList.add("invisible")
      this.#before.get(cell.dataset.cell).snapshot = this.#serialize(form)
    }
    this.#editing = { cell, form, snapshot: this.#before.get(cell.dataset.cell)?.snapshot }
    const control = form.querySelector("input:not([type=hidden]), select")
    control.focus()
    control.select?.()
  }

  #save({ focus }) {
    const { cell, form, snapshot } = this.#editing
    this.#editing = null
    if (this.#serialize(form) === snapshot) return this.#restore(cell.dataset.cell, focus)

    const display = cell.querySelector("[data-display]")
    display.textContent = this.#shown(form)
    display.classList.remove("invisible")
    cell.querySelector(":scope > p")?.remove()
    if (focus) {
      this.#refocus = cell.dataset.cell
      cell.focus()
    }
    form.classList.add("hidden")
    cell.dataset.busy = ""
    form.requestSubmit()
  }

  #cancel() {
    const { cell } = this.#editing
    this.#editing = null
    this.#restore(cell.dataset.cell, true)
  }

  #toggle(cell) {
    if (cell.dataset.busy !== undefined) return this.#activate(cell)

    const template = cell.querySelector("template")
    this.#before.set(cell.dataset.cell, { html: cell.outerHTML })
    const form = template.content.firstElementChild.cloneNode(true)
    cell.querySelector("[data-display]").textContent = template.dataset.label
    cell.dataset.busy = ""
    cell.append(form)
    this.#refocus = document.activeElement === cell ? cell.dataset.cell : null
    form.requestSubmit()
  }

  // The cell as it was before the edit: what Esc, an unchanged value and a failed request bring back.
  #restore(id, focus = false) {
    const before = this.#before.get(id)
    const cell = this.#find(id)
    this.#before.delete(id)
    if (!before || !cell) return

    if (focus) this.#refocus = id
    cell.outerHTML = before.html
  }

  // Through a link, so the frame, the address and the history behave as for the record's own link.
  #openPanel(url) {
    const link = document.createElement("a")
    link.href = url
    link.hidden = true
    if (this.frameValue) Object.assign(link.dataset, { turboFrame: this.frameValue, turboAction: "advance" })
    this.element.append(link)
    link.click()
    link.remove()
  }

  #move(cell, rows, columns, saving = false) {
    const row = cell.closest("tr")
    const rowsList = Array.from(this.element.querySelectorAll("tbody tr"))
    const cells = this.#rowCells(cell)
    let rowIndex = rowsList.indexOf(row) + rows
    let columnIndex = cells.indexOf(cell) + columns
    if (saving && columnIndex >= cells.length && rowIndex + 1 < rowsList.length) [rowIndex, columnIndex] = [rowIndex + 1, 0]
    if (saving && columnIndex < 0 && rowIndex > 0) [rowIndex, columnIndex] = [rowIndex - 1, cells.length - 1]

    const target = rowsList[rowIndex] && this.#rowCells(rowsList[rowIndex].firstElementChild)[columnIndex]
    this.#select(target || cell)
  }

  // Moving on drops a pending focus: an answer that arrives later does not take the focus back.
  #select(cell, focus = true) {
    if (!cell) return

    if (cell.dataset.cell !== this.#refocus) this.#refocus = null
    if (cell.dataset.cell !== this.#pending) this.#pending = null
    const previous = this.#selected && this.#find(this.#selected)
    if (previous && previous !== cell) previous.tabIndex = -1
    cell.tabIndex = 0
    this.#selected = cell.dataset.cell
    if (focus) {
      cell.focus()
      cell.scrollIntoView({ block: "nearest", inline: "nearest" })
    }
  }

  // By data-cell, not id (DataGrid::Cell says why).
  #find(key) {
    return this.element.querySelector(`[data-cell="${key}"]`)
  }

  #rowCells(cell) {
    return Array.from(cell.closest("tr").querySelectorAll("[data-data-grid-target~=cell]"))
  }

  #cellOf(element) {
    const cell = element instanceof Element ? element.closest("[data-data-grid-target~=cell]") : null
    return cell && this.element.contains(cell) ? cell : null
  }

  #serialize(form) {
    return new URLSearchParams(new FormData(form)).toString()
  }

  // What the cell shows until the server answers: the option chosen, else the text typed.
  #shown(form) {
    const select = form.querySelector("select")
    if (select) return select.selectedOptions[0]?.text ?? ""

    return form.querySelector("input:not([type=hidden])").value
  }

  #toast() {
    const region = document.getElementById("toasts")
    if (region && this.hasFailedTarget) region.append(this.failedTarget.content.cloneNode(true))
  }
}
