import { Controller } from "@hotwired/stimulus"

// Ui::CodePanel: shows the variant that matches every selector's choice and points Copy at it (disabled
// when the variant has no code). A choice made in the tabs or in the select below lg shows in both.
// A click on a line that carries a field key asks Ui::GuideFields to mark it (`ui--code-panel:mark`).
export default class extends Controller {
  static targets = ["variant", "copy", "select"]

  connect() {
    this.choice = {}
    this.element.querySelectorAll("[role=tablist]").forEach((list) => {
      const selected = list.querySelector("[aria-selected=true]")
      if (selected) this.choice[list.getAttribute("data-ui--tab-list-key-value")] = selected.dataset.value
    })
  }

  pick(event) {
    this.show(event.detail.key, event.detail.value)
  }

  choose(event) {
    this.show(event.target.dataset.key, event.target.value)
  }

  mark(event) {
    this.dispatch("mark", { detail: { key: event.currentTarget.dataset.fieldKey } })
  }

  show(key, value) {
    this.choice[key] = value
    this.sync(key, value)
    this.variantTargets.forEach((variant) => {
      const match = JSON.parse(variant.dataset.match)
      const shown = Object.entries(this.choice).every(([each, chosen]) => match[each] === undefined || match[each] === chosen)
      variant.hidden = !shown
      if (shown && this.hasCopyTarget) {
        this.copyTarget.dataset.clipboardTextValue = variant.dataset.code
        this.copyTarget.querySelector("button").disabled = variant.dataset.code === ""
      }
    })
  }

  sync(key, value) {
    this.element.querySelectorAll(`[role=tablist][data-ui--tab-list-key-value="${key}"] [role=tab]`).forEach((tab) => {
      const selected = tab.dataset.value === value
      tab.setAttribute("aria-selected", String(selected))
      tab.tabIndex = selected ? 0 : -1
    })
    this.selectTargets.filter((select) => select.dataset.key === key).forEach((select) => {
      select.value = value
      select.parentElement.querySelector("[data-dot]").dataset.tone = select.selectedOptions[0]?.dataset.tone || ""
    })
  }
}
