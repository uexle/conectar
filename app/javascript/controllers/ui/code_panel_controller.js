import { Controller } from "@hotwired/stimulus"

// Ui::CodePanel: shows the variant that matches every tab list's choice and points Copy at it.
export default class extends Controller {
  static targets = ["variant", "copy"]

  connect() {
    this.choice = {}
    this.element.querySelectorAll("[role=tablist]").forEach((list) => {
      const selected = list.querySelector("[aria-selected=true]")
      if (selected) this.choice[list.getAttribute("data-ui--tab-list-key-value")] = selected.dataset.value
    })
  }

  pick(event) {
    this.choice[event.detail.key] = event.detail.value
    this.variantTargets.forEach((variant) => {
      const match = JSON.parse(variant.dataset.match)
      const shown = Object.entries(this.choice).every(([key, value]) => match[key] === undefined || match[key] === value)
      variant.hidden = !shown
      if (shown && this.hasCopyTarget) this.copyTarget.dataset.clipboardTextValue = variant.dataset.code
    })
  }
}
