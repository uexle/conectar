import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "list", "template", "row", "preview" ]

  add() {
    const html = this.templateTarget.innerHTML.replaceAll("__INDEX__", String(Date.now()))
    this.listTarget.insertAdjacentHTML("beforeend", html)
    const row = this.listTarget.lastElementChild
    row?.querySelector("input[type='text']")?.focus()
    this.dispatch("changed")
  }

  remove(event) {
    const row = event.currentTarget.closest("[data-schema-enum-target='row']")
    if (!row) return

    const rows = this.listTarget.querySelectorAll("[data-schema-enum-target='row']")
    if (rows.length <= 1) {
      const field = row.querySelector("input[type='text']")
      if (field) field.value = ""
      this.#syncRow(row)
      field?.focus()
      this.dispatch("changed")
      return
    }

    row.remove()
    this.dispatch("changed")
  }

  sync(event) {
    const row = event.target.closest("[data-schema-enum-target='row']")
    if (row) this.#syncRow(row)
    this.dispatch("changed")
  }

  #syncRow(row) {
    const preview = row.querySelector("[data-schema-enum-target='preview']")
    if (!preview) return

    const field = row.querySelector("input[type='text']")
    const selected = row.querySelector("input[type='radio']:checked")
    preview.textContent = (field?.value || "").trim() || preview.dataset.placeholder || ""
    preview.className = `badge badge-sm font-normal whitespace-nowrap ${selected?.dataset.badgeClass || "badge-ghost"}`
  }
}
