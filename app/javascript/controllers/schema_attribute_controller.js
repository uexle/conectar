import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "kind", "relation", "enumeration" ]

  connect() {
    this.sync()
  }

  sync() {
    const kind = this.hasKindTarget ? this.kindTarget.value : ""
    this.#toggle(this.relationTarget, kind === "relation")
    this.#toggle(this.enumerationTarget, kind === "enumeration")
  }

  #toggle(element, show) {
    element.hidden = !show
    element.querySelectorAll("input, select, textarea").forEach((field) => {
      if (field.dataset.schemaLocked === "true") return

      field.disabled = !show
    })
  }
}
