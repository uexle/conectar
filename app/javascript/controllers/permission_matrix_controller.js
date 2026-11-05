import { Controller } from "@hotwired/stimulus"

// The role editor: the profiles of PermissionMatrix only fill its boxes, and touching a box finds
// the profile again (or "Custom"). It counts what changed, refreshes the sentences of what the role
// will do before saving and takes the shortcuts: 1-5 (profile of the card in focus), ⌘/Ctrl+S, Esc.
export default class extends Controller {
  static targets = [ "card", "row", "box", "name", "count", "preview", "discard", "submit" ]
  static values = { profiles: Object, labels: Object, previewUrl: String, roleId: String }

  connect() {
    this.order = Object.keys(this.profilesValue)
    this.initial = this.rowTargets.map((row) => this.signature(row))
    this.focused = this.cardTargets.find((card) => card.dataset.open === "true")
    this.refreshCount()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  open(event) {
    const card = this.cardTargets.find((item) => item.dataset.card === event.currentTarget.dataset.card)
    this.cardTargets.forEach((item) => { item.dataset.open = String(item === card) })
    this.focused = card
  }

  choose(event) {
    const card = event.currentTarget.closest("section[data-card]")
    this.focused = card
    this.fill(card, event.target.value)
    this.markProfile(card)
    this.afterChange()
  }

  changed(event) {
    if (event.target.name?.startsWith("profile[")) return

    const row = event.target.closest("tr")
    if (row) this.showScope(row)
    const card = event.target.closest("section[data-card]")
    if (card && card.dataset.general !== "true") {
      this.focused = card
      this.markProfile(card)
    }
    this.afterChange()
  }

  shortcut(event) {
    if (event.defaultPrevented || event.isComposing || event.altKey || event.shiftKey) return
    if (document.querySelector("dialog[open], [popover]:popover-open")) return

    if (event.metaKey || event.ctrlKey) {
      if (event.key.toLowerCase() !== "s" || !this.hasSubmitTarget) return
      event.preventDefault()
      if (!event.repeat && !this.submitTarget.disabled) this.element.requestSubmit(this.submitTarget)
      return
    }
    if (event.repeat || event.target.closest?.("input, textarea, select, [contenteditable]:not([contenteditable=false])")) return

    if (event.key === "Escape" && this.hasDiscardTarget) {
      event.preventDefault()
      this.discardTarget.click()
    } else if (/^[1-5]$/.test(event.key) && this.focused && !this.focused.querySelector("input:disabled")) {
      event.preventDefault()
      const profile = this.order[Number(event.key) - 1]
      if (!profile) return
      this.fill(this.focused, profile)
      this.markProfile(this.focused)
      this.afterChange()
    }
  }

  fill(card, profile) {
    const spec = this.profilesValue[profile]
    this.rowsOf(card).forEach((row) => {
      const kind = row.dataset.kind === "schema" ? "schema" : (row.dataset.owned === "true" ? "owned" : "unowned")
      const [ actions, scope ] = spec[kind] || [ [], null ]
      this.boxesOf(row).forEach((box) => { box.checked = actions.includes(box.dataset.verb) })
      if (scope) this.scopeRadios(row).forEach((radio) => { radio.checked = radio.value === scope })
      this.showScope(row)
    })
  }

  // The profile of the card, from its boxes; none matches: no radio checked and the label says so.
  markProfile(card) {
    const found = this.order.find((profile) => this.rowsOf(card).every((row) => this.matches(row, this.profilesValue[profile])))
    card.dataset.profile = found || ""
    card.querySelectorAll("input[name^='profile[']").forEach((radio) => { radio.checked = radio.value === found })
    const label = card.querySelector("[data-permission-matrix-target~=profileLabel]")
    if (label) label.textContent = this.labelsValue[found || "custom"]
  }

  matches(row, spec) {
    const kind = row.dataset.kind === "schema" ? "schema" : (row.dataset.owned === "true" ? "owned" : "unowned")
    const expected = spec[kind]
    const actions = this.checkedVerbs(row)
    if (!expected) return actions.length === 0
    if (actions.join() !== [ ...expected[0] ].sort().join()) return false

    return kind !== "owned" || this.scopeOf(row) === expected[1]
  }

  afterChange() {
    this.refreshCount()
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.refreshPreview(), 150)
  }

  refreshCount() {
    if (!this.hasCountTarget) return
    const rows = this.rowTargets.filter((row, index) => this.signature(row) !== this.initial[index]).length
    const renamed = this.hasNameTarget && this.nameTarget.value !== this.nameTarget.defaultValue ? 1 : 0
    const total = rows + renamed
    this.countTarget.textContent = total === 0 ? this.labelsValue.no_changes : this.labelsValue[total === 1 ? "one_change" : "many_changes"].replace("%{count}", total)
  }

  refreshPreview() {
    if (!this.hasPreviewTarget || !this.previewUrlValue) return
    const url = new URL(this.previewUrlValue, window.location.href)
    if (this.roleIdValue) url.searchParams.set("role_id", this.roleIdValue)
    this.rowTargets.forEach((row) => {
      const verbs = this.checkedVerbs(row)
      if (verbs.length === 0) return
      const base = `permissions[${row.dataset.card === "*general" ? "*" : row.dataset.card}][${row.dataset.key}]`
      const all = this.boxesOf(row).length === verbs.length
      ;(all ? [ "manage" ] : verbs).forEach((verb) => url.searchParams.append(`${base}[actions][]`, verb))
      const scope = this.scopeOf(row)
      if (scope) url.searchParams.set(`${base}[scope]`, scope)
    })
    this.previewTarget.src = url.toString()
  }

  showScope(row) {
    const wrapper = row.querySelector("[data-permission-matrix-target~=scope]")
    if (wrapper) wrapper.hidden = this.checkedVerbs(row).length === 0
  }

  signature(row) {
    return `${this.checkedVerbs(row).join()}|${this.checkedVerbs(row).length ? this.scopeOf(row) : ""}`
  }

  scopeOf(row) {
    const radio = this.scopeRadios(row).find((item) => item.checked)
    if (radio) return radio.value
    return row.querySelector("input[type=hidden][name$='[scope]']")?.value
  }

  rowsOf(card) { return this.rowTargets.filter((row) => row.dataset.card === card.dataset.card) }
  boxesOf(row) { return this.boxTargets.filter((box) => row.contains(box)) }
  checkedVerbs(row) { return this.boxesOf(row).filter((box) => box.checked).map((box) => box.dataset.verb).sort() }
  scopeRadios(row) { return [ ...row.querySelectorAll("input[type=radio]") ] }
}
