import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "kind", "relation", "enumeration", "cardinality", "junction", "required", "uniqueLabel", "defaultValue", "defaultField", "defaultEnum" ]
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
    this.#syncDefault(kind)
    if (this.hasUniqueLabelTarget) {
      this.uniqueLabelTarget.textContent = manyToMany ? this.uniquePairValue : this.uniqueValue
    }
  }

  syncDefaultOptions() {
    if (!this.hasEnumerationTarget) return

    const names = [ ...this.enumerationTarget.querySelectorAll("input[type='text']") ]
      .map((field) => field.value.trim())
      .filter((name, index, all) => name && all.indexOf(name) === index)
    this.defaultEnumTargets.forEach((select) => {
      const current = select.value
      select.replaceChildren(new Option("", ""), ...names.map((name) => new Option(name, name)))
      select.value = names.includes(current) ? current : ""
    })
  }

  #syncDefault(kind) {
    this.defaultFieldTargets.forEach((field) => {
      const match = field.dataset.defaultKinds.split(" ").includes(kind)
      field.disabled = !match
      field.hidden = !match
    })
    this.defaultValueTargets.forEach((group) => {
      group.hidden = !group.querySelector("[data-default-kinds]:not([hidden])")
    })
  }

  #toggle(element, show) {
    element.querySelectorAll("input, select, textarea").forEach((field) => {
      if (field.dataset.schemaLocked === "true") return

      field.disabled = !show
    })
    element.hidden = !show
  }
}
