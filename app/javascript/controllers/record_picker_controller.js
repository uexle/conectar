import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "query", "results", "value", "selected", "addIds", "removeIds", "chip", "chipTemplate", "empty" ]
  static values = {
    url: String,
    debounce: { type: Number, default: 200 },
    multiple: { type: Boolean, default: false },
    originalIds: { type: Array, default: [] },
    removeLabel: { type: String, default: "" }
  }
  #timer = null

  // Lifecycle
  connect() {
    this.#toggleSelected()
  }

  disconnect() {
    clearTimeout(this.#timer)
  }

  // Actions
  open() {
    if (this.hasQueryTarget) this.queryTarget.select()
    this.#fetch({ q: "" })
  }

  search() {
    clearTimeout(this.#timer)
    this.#timer = setTimeout(() => this.#fetch(), this.debounceValue)
  }

  pick(event) {
    const id = String(event.params.id)
    const label = event.params.label
    if (!id) return

    if (this.multipleValue) {
      this.#addMultiple(id, label)
      if (this.hasQueryTarget) this.queryTarget.value = ""
      this.#fetch()
      return
    }

    if (this.hasValueTarget) this.valueTarget.value = id
    if (this.hasQueryTarget) this.queryTarget.value = label
    this.resultsTarget.replaceChildren()
    this.resultsTarget.hidden = true
    this.#syncExpanded()
  }

  remove(event) {
    const id = String(event.params.id)
    if (!id) return

    this.chipTargets.filter((chip) => chip.dataset.id === id).forEach((chip) => chip.remove())
    if (this.hasAddIdsTarget) {
      this.addIdsTarget.querySelectorAll(`input[value="${id}"]`).forEach((input) => input.remove())
    }
    if (this.originalIdsValue.map(String).includes(id)) this.#appendHidden("removeIds", id)
    this.#toggleSelected()
    this.#fetch()
  }

  // Private
  #fetch(options = {}) {
    if (!this.hasResultsTarget) return

    const url = new URL(this.urlValue, window.location.origin)
    const q = Object.hasOwn(options, "q") ? options.q : (this.hasQueryTarget ? this.queryTarget.value : "")
    url.searchParams.set("q", q)
    if (this.multipleValue) {
      this.#selectedIds().forEach((id) => url.searchParams.append("exclude_ids[]", id))
    }
    this.#load(url)
  }

  async #load(url) {
    const response = await fetch(url, { headers: { Accept: "text/html" }, credentials: "same-origin" })
    if (!response.ok) return

    const doc = new DOMParser().parseFromString(await response.text(), "text/html")
    this.resultsTarget.replaceChildren(...Array.from(doc.body.children))
    const hasPicks = Boolean(this.resultsTarget.querySelector("[data-action='record-picker#pick']"))
    const q = this.hasQueryTarget ? this.queryTarget.value.trim() : ""
    this.resultsTarget.hidden = this.resultsTarget.childElementCount === 0 ||
      (this.multipleValue && !hasPicks && q === "")
    this.#syncExpanded()
  }

  #selectedIds() {
    const ids = new Set(this.originalIdsValue.map(String))
    if (this.hasAddIdsTarget) {
      this.addIdsTarget.querySelectorAll("input").forEach((input) => ids.add(input.value))
    }
    if (this.hasRemoveIdsTarget) {
      this.removeIdsTarget.querySelectorAll("input").forEach((input) => ids.delete(input.value))
    }
    this.chipTargets.forEach((chip) => {
      const hidden = chip.querySelector("input[type='hidden']")
      if (hidden?.value) ids.add(hidden.value)
    })
    if (this.hasValueTarget && this.valueTarget.value) ids.add(this.valueTarget.value)
    return [ ...ids ].filter(Boolean)
  }

  #addMultiple(id, label) {
    if (this.#selectedIds().includes(id)) return

    if (this.hasRemoveIdsTarget) {
      this.removeIdsTarget.querySelectorAll(`input[value="${id}"]`).forEach((input) => input.remove())
    }
    if (!this.originalIdsValue.map(String).includes(id)) this.#appendHidden("addIds", id)
    if (!this.hasSelectedTarget || !this.hasChipTemplateTarget) return
    if (this.selectedTarget.querySelector(`[data-id="${id}"]`)) return

    const node = this.chipTemplateTarget.content.firstElementChild.cloneNode(true)
    node.dataset.id = id
    const hidden = node.querySelector("input[type='hidden']")
    if (hidden) hidden.value = id
    const labelNode = node.querySelector("[data-chip-label]")
    if (labelNode) labelNode.textContent = label
    const button = node.querySelector("button")
    if (button) {
      button.dataset.recordPickerIdParam = id
      button.setAttribute("aria-label", this.removeLabelValue ? this.removeLabelValue.replace("%{name}", label) : label)
    }
    this.selectedTarget.append(node)
    this.#toggleSelected()
  }

  #toggleSelected() {
    if (this.hasEmptyTarget) this.emptyTarget.hidden = this.chipTargets.length > 0
    if (!this.hasSelectedTarget) return

    this.selectedTarget.hidden = this.hasEmptyTarget ? false : this.chipTargets.length === 0
  }

  #syncExpanded() {
    if (!this.hasQueryTarget || !this.hasResultsTarget) return

    this.queryTarget.setAttribute("aria-expanded", String(!this.resultsTarget.hidden))
  }

  #appendHidden(targetName, id) {
    if (targetName === "addIds" && !this.hasAddIdsTarget) return
    if (targetName === "removeIds" && !this.hasRemoveIdsTarget) return

    const holder = targetName === "addIds" ? this.addIdsTarget : this.removeIdsTarget
    if (holder.querySelector(`input[value="${id}"]`)) return

    const input = document.createElement("input")
    input.type = "hidden"
    input.name = holder.dataset.param
    input.value = id
    holder.append(input)
  }
}
