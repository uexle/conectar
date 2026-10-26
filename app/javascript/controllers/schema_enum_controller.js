import { Controller } from "@hotwired/stimulus"

// The values of an enumeration in the inspector: add one at the end, remove one that is not applied,
// and keep each row's swatch in the color chosen (`dots`: the dot class of each color).
export default class extends Controller {
  static targets = [ "list", "template", "row" ]
  static values = { dots: Object, colorOf: String }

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
    const picked = event.target.type === "radio" ? event.target : null
    if (dot && picked) {
      Object.values(this.dotsValue).forEach((name) => dot.classList.remove(name))
      dot.classList.add(this.dotsValue[picked.value] || this.dotsValue.ghost)
      const swatch = row.querySelector("[data-schema-enum-target='swatch']")
      const name = picked.getAttribute("aria-label")
      swatch?.setAttribute("title", name)
      swatch?.setAttribute("aria-label", this.colorOfValue.replace("%{color}", name))
    }
    this.dispatch("changed")
  }

  // A color picked with the pointer closes the colors; the arrow keys keep them open to browse.
  close(event) {
    if (event.detail === 0) return

    const panel = event.currentTarget.closest("[popover]")
    if (!panel?.matches(":popover-open")) return

    panel.hidePopover()
    panel.closest("[data-schema-enum-target='row']")?.querySelector("[data-schema-enum-target='swatch']")?.focus()
  }
}
