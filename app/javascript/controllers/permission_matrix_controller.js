import { Controller } from "@hotwired/stimulus"

// The role editor: the profiles of PermissionMatrix only fill its boxes, and touching a box finds
// the profile again (or "Custom", which is shown but fills nothing). One card is open at a time. It
// counts what changed and takes the shortcuts: 1-5 (profile of the card in focus), ⌘/Ctrl+S, Esc.
// When the matrix lays out as rows (its own width under 48rem: the table head is gone) the open card
// goes to the top and the others keep their order; the bare selects there (profile and "Which") are
// copies of the radios that are posted. Each change refreshes the summary (`role_summary` frame) and
// its badge, the count of changes.
export default class extends Controller {
  static targets = [ "card", "row", "box", "scroller", "name", "count", "discard", "submit", "badge", "summary" ]
  static values = { profiles: Object, labels: Object }

  connect() {
    this.order = Object.keys(this.profilesValue)
    this.initial = this.rowTargets.map((row) => this.signature(row))
    this.focused = this.cardTargets.find((card) => card.dataset.open === "true")
    this.home = [ ...this.cardTargets ]
    this.reduced = window.matchMedia("(prefers-reduced-motion: reduce)")
    this.rows = this.isRows()
    this.arrange()
    const root = this.element.querySelector("[data-permission-matrix-root]")
    if (root) {
      this.observer = new ResizeObserver(() => {
        const rows = this.isRows()
        if (rows !== this.rows) {
          this.rows = rows
          this.arrange()
        }
        this.scrollerTargets.forEach((scroller) => {
          const scrollable = scroller.scrollWidth > scroller.clientWidth
          if (scrollable) {
            scroller.setAttribute("role", "region")
            scroller.setAttribute("aria-labelledby", scroller.closest("section").getAttribute("aria-labelledby"))
            scroller.tabIndex = 0
          } else {
            scroller.removeAttribute("role")
            scroller.removeAttribute("aria-labelledby")
            scroller.removeAttribute("tabindex")
          }
        })
      })
      this.observer.observe(root)
      this.scrollerTargets.forEach((scroller) => {
        this.observer.observe(scroller)
        this.observer.observe(scroller.firstElementChild)
      })
    }
    this.refreshCount()
  }

  disconnect() {
    this.request?.abort()
    this.observer?.disconnect()
    clearTimeout(this.pending)
  }

  isRows() {
    const head = this.element.querySelector("[data-permission-matrix-root] thead")
    return !!head && getComputedStyle(head).display === "none"
  }

  open(event) {
    const card = this.cardTargets.find((item) => item.dataset.card === event.currentTarget.dataset.card)
    this.cardTargets.forEach((item) => { item.dataset.open = String(item === card) })
    this.focused = card
    if (this.rows) this.arrange()
    card.querySelector("h3")?.focus({ preventScroll: this.rows })
    if (!this.rows) return

    // It went to the top: scroll there and let it rise into place (only a fade under reduced motion).
    card.scrollIntoView({ block: "start", behavior: this.reduced.matches ? "auto" : "smooth" })
    const frames = this.reduced.matches ? [ { opacity: 0 }, { opacity: 1 } ] : [ { opacity: 0, transform: "translateY(16px)" }, { opacity: 1, transform: "none" } ]
    card.animate(frames, { duration: 220, easing: "cubic-bezier(.2,.8,.2,1)" })
  }

  // Rows: the open card first, the others in their own order. Table: always their own order.
  arrange() {
    const open = this.rows && this.home.find((card) => card.dataset.open === "true")
    const order = open ? [ open, ...this.home.filter((card) => card !== open) ] : this.home
    order.forEach((card) => card.parentElement.append(card))
  }

  choose(event) {
    const card = event.currentTarget.closest("section[data-card]")
    this.focused = card
    if (event.target.value === "custom") return
    this.fill(card, event.target.value)
    this.markProfile(card)
    this.afterChange()
  }

  changed(event) {
    if (event.target.name?.startsWith("profile")) return

    if (event.target.matches?.("select[data-scope-pick]")) this.pickScope(event.target)
    const row = event.target.closest("tr")
    if (row) this.showScope(row)
    const card = event.target.closest("section[data-card]")
    if (card) this.focused = card
    if (card?.dataset.general === "true") this.markGeneral(card)
    else if (card) this.markProfile(card)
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
    } else if (/^[1-5]$/.test(event.key) && this.focused && this.focused.dataset.general !== "true" && !this.focused.querySelector("input:disabled")) {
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
    card.querySelectorAll("input[name^='profile[']").forEach((radio) => { radio.checked = radio.value === (found || "custom") })
    card.querySelectorAll("select[data-profile-pick]").forEach((select) => { select.value = found || "custom" })
    this.labelsOf(card).forEach((label) => { label.textContent = this.labelsValue[found || "custom"] })
  }

  // How many areas of General grant something, for its closed header.
  markGeneral(card) {
    const count = this.rowsOf(card).filter((row) => this.checkedVerbs(row).length > 0).length
    const text = count === 0 ? this.labelsValue.general_none : (count === 1 ? this.labelsValue.general_one : this.labelsValue.general_many.replace("%{count}", count))
    this.labelsOf(card).forEach((label) => { label.textContent = text })
  }

  // The bare "Which" select of a narrow row checks the radio that is posted.
  pickScope(select) {
    this.scopeRadios(select.closest("tr")).forEach((radio) => { radio.checked = radio.value === select.value })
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
    this.refreshSummary()
  }

  // The summary of what the boxes would allow, from the server, a moment after the last change. A
  // POST: a role over many projects does not fit in a query string. A newer change drops the older answer.
  refreshSummary() {
    if (!this.hasSummaryTarget) return
    const url = this.summaryTarget.closest("[data-url]")?.dataset.url
    if (!url) return
    clearTimeout(this.pending)
    this.pending = setTimeout(() => this.fetchSummary(url), 300)
  }

  async fetchSummary(url) {
    this.request?.abort()
    const request = this.request = new AbortController()
    const body = new FormData()
    new FormData(this.element).forEach((value, key) => { if (key.startsWith("permissions[")) body.append(key, value) })
    try {
      const response = await fetch(url, { method: "POST", body, signal: request.signal,
        headers: { Accept: "text/html", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content ?? "" } })
      if (!response.ok) return
      const frame = new DOMParser().parseFromString(await response.text(), "text/html").getElementById(this.summaryTarget.id)
      if (frame && this.request === request) this.summaryTarget.replaceChildren(...frame.childNodes)
    } catch (error) {
      if (error.name !== "AbortError") throw error
    }
  }

  refreshCount() {
    if (!this.hasCountTarget) return
    const rows = this.rowTargets.filter((row, index) => this.signature(row) !== this.initial[index]).length
    const renamed = this.hasNameTarget && this.nameTarget.value !== this.nameTarget.defaultValue ? 1 : 0
    const total = rows + renamed
    this.countTarget.textContent = total === 0 ? this.labelsValue.no_changes : this.labelsValue[total === 1 ? "one_change" : "many_changes"].replace("%{count}", total)
    this.showBadge(total)
  }

  // The summary's mark: the info icon with nothing changed, else a circle with the count (1-9, then +).
  showBadge(total) {
    if (!this.hasBadgeTarget) return
    const count = this.badgeTarget.querySelector("[data-badge-count]")
    this.badgeTarget.querySelector("[data-badge-info]").hidden = total > 0
    count.classList.toggle("hidden", total === 0)
    count.classList.toggle("flex", total > 0)
    count.textContent = total > 9 ? "+" : String(total)
  }

  showScope(row) {
    const hidden = this.checkedVerbs(row).length === 0
    row.querySelectorAll("[data-permission-matrix-target~=scope]").forEach((wrapper) => { wrapper.hidden = hidden })
    const pick = row.querySelector("select[data-scope-pick]")
    if (pick) pick.value = this.scopeOf(row)
  }

  signature(row) {
    return `${this.checkedVerbs(row).join()}|${this.checkedVerbs(row).length ? this.scopeOf(row) : ""}`
  }

  scopeOf(row) {
    const radio = this.scopeRadios(row).find((item) => item.checked)
    if (radio) return radio.value
    return row.querySelector("input[type=hidden][name$='[scope]']")?.value
  }

  labelsOf(card) { return card.querySelectorAll("[data-permission-matrix-target~=profileLabel]") }
  rowsOf(card) { return this.rowTargets.filter((row) => row.dataset.card === card.dataset.card) }
  boxesOf(row) { return this.boxTargets.filter((box) => row.contains(box)) }
  checkedVerbs(row) { return this.boxesOf(row).filter((box) => box.checked).map((box) => box.dataset.verb).sort() }
  scopeRadios(row) { return [ ...row.querySelectorAll("input[type=radio]") ] }
}
