import { Controller } from "@hotwired/stimulus"

// Ui::GuideFields: opens and closes the list (closed below lg on arrival) and marks one key at a time,
// on its field (aria-pressed) and on every code line that carries it (data-marked). A second click on
// the same key, in the column or in the example, clears the mark.
export default class extends Controller {
  static targets = ["toggle", "list", "field"]

  connect() {
    if (!window.matchMedia("(min-width: 64rem)").matches) this.open(false)
  }

  toggle() {
    this.open(this.toggleTarget.getAttribute("aria-expanded") !== "true")
  }

  open(open) {
    this.toggleTarget.setAttribute("aria-expanded", String(open))
    this.listTarget.hidden = !open
  }

  pick(event) {
    this.apply(event.currentTarget.dataset.key)
  }

  mark(event) {
    this.apply(event.detail.key)
  }

  apply(key) {
    this.key = key === this.key ? null : key
    this.fieldTargets.forEach((field) => field.setAttribute("aria-pressed", String(field.dataset.key === this.key)))
    document.querySelectorAll("[data-field-key]").forEach((line) => line.toggleAttribute("data-marked", line.dataset.fieldKey === this.key))
  }
}
