import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "kind", "relation", "enumeration", "cardinality", "junction", "required", "unique", "defaultValue", "defaultField", "defaultEnum", "history" ]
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
    if (this.hasHistoryTarget) this.#toggle(this.historyTarget, this.historyTarget.dataset.historyKinds.split(" ").includes(kind))
    // The switch's text sits in the span beside the control: "Unique", or "Unique pair" on a many-to-many.
    const label = this.hasUniqueTarget ? this.uniqueTarget.querySelector("label > span") : null
    if (label) label.textContent = manyToMany ? this.uniquePairValue : this.uniqueValue
  }

  syncDefaultOptions() {
    if (!this.hasEnumerationTarget) return

    const names = [ ...this.enumerationTarget.querySelectorAll("input[type='text']") ]
      .map((field) => field.value.trim())
      .filter((name, index, all) => name && all.indexOf(name) === index)
    this.defaultEnumTargets.forEach((wrapper) => {
      const select = wrapper.querySelector("select")
      if (!select) return

      const current = select.value
      select.replaceChildren(new Option("", ""), ...names.map((name) => new Option(name, name)))
      select.value = names.includes(current) ? current : ""
    })
  }

  // Each kind that takes a value has its own control (a wrapper with its inputs); only the one of
  // the kind chosen shows and submits, unless the inspector is read-only.
  #syncDefault(kind) {
    this.defaultFieldTargets.forEach((wrapper) => {
      const match = wrapper.dataset.defaultKinds.split(" ").includes(kind)
      wrapper.querySelectorAll("input, select").forEach((field) => {
        if (field.dataset.schemaLocked !== "true") field.disabled = !match
      })
      wrapper.hidden = !match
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
