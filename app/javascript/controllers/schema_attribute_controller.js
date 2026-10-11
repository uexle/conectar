import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "kind", "relation", "enumeration", "cardinality", "junction", "required", "uniqueLabel" ]
  static values = { unique: String, uniquePair: String }

  connect() {
    this.sync()
  }

  sync() {
    const kind = this.hasKindTarget ? this.kindTarget.value : ""
    const cardinality = this.hasCardinalityTarget ? this.cardinalityTarget.value : ""
    const manyToMany = kind === "relation" && cardinality === "n_to_n"
    if (this.hasRelationTarget) this.#toggle(this.relationTarget, kind === "relation")
    if (this.hasEnumerationTarget) this.#toggle(this.enumerationTarget, kind === "enumeration")
    if (this.hasJunctionTarget) this.#toggle(this.junctionTarget, manyToMany)
    if (this.hasRequiredTarget) this.#toggle(this.requiredTarget, !manyToMany)
    if (this.hasUniqueLabelTarget) {
      this.uniqueLabelTarget.textContent = manyToMany ? this.uniquePairValue : this.uniqueValue
    }
  }

  #toggle(element, show) {
    element.querySelectorAll("input, select, textarea").forEach((field) => {
      if (field.dataset.schemaLocked === "true") return

      field.disabled = !show
    })
    element.hidden = !show
  }
}
