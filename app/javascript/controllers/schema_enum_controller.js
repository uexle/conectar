import { Controller } from "@hotwired/stimulus"

// The values of an enumeration in the inspector: add one at the end, remove one that is not applied,
// and keep each row's dot in the color chosen (`dots`: the dot class of each color).
export default class extends Controller {
  static targets = [ "list", "template", "row" ]
  static values = { dots: Object }

  add() {
    const html = this.templateTarget.innerHTML.replaceAll("__INDEX__", String(Date.now()))
    this.listTarget.insertAdjacentHTML("beforeend", html)
    this.listTarget.lastElementChild?.querySelector("input[type='text']")?.focus()
    this.dispatch("changed")
  }

  remove(event) {
    const row = event.currentTarget.closest("[data-schema-enum-target='row']")
    if (!row) return

    if (this.rowTargets.length <= 1) {
      const field = row.querySelector("input[type='text']")
      if (field) field.value = ""
      field?.focus()
    } else {
      row.remove()
    }
    this.dispatch("changed")
  }

  sync(event) {
    const row = event.target.closest("[data-schema-enum-target='row']")
    const dot = row?.querySelector("[data-schema-enum-target='dot']")
    const color = row?.querySelector("select")?.value
    if (dot && color) {
      Object.values(this.dotsValue).forEach((name) => dot.classList.remove(name))
      dot.classList.add(this.dotsValue[color] || this.dotsValue.ghost)
    }
    this.dispatch("changed")
  }
}
