import { Controller } from "@hotwired/stimulus"

// Ui::GuideNav: the search hides the items whose label does not contain the text (accents and case
// do not count), says so when none is left and announces how many are left. The narrow select opens
// the chosen section on Enter or a pointer pick, never while the keyboard browses it (WCAG 3.2.2): a
// key that moves the choice of the closed select fires `change` between its keydown and keyup, so a
// change in that gap only moves the choice; leaving the field puts the current section back and ends the browsing (Tab moves the focus, so its keyup
// never reaches the select and must not count as browsing).
export default class extends Controller {
  static targets = ["item", "group", "empty", "status"]
  static values = { one: String, other: String, empty: String }

  filter(event) {
    const query = this.normalize(event.target.value)
    this.itemTargets.forEach((item) => { item.hidden = !this.normalize(item.dataset.label).includes(query) })
    this.groupTargets.forEach((group) => {
      group.hidden = !group.querySelector("[data-ui--guide-nav-target=item]:not([hidden])")
    })
    const left = this.itemTargets.filter((item) => !item.hidden).length
    this.emptyTarget.hidden = left > 0
    this.statusTarget.textContent = query ? this.announce(left) : ""
  }

  announce(left) {
    if (left === 0) return this.emptyValue
    return (left === 1 ? this.oneValue : this.otherValue).replace("%{count}", left)
  }

  browse(event) {
    if (event.key === "Enter") {
      event.preventDefault()
      if (event.target.value !== this.current(event.target)) this.visit(event.target.value)
    } else if (event.key !== "Tab") {
      this.browsing = true
    }
  }

  settle() {
    this.browsing = false
  }

  go(event) {
    if (!this.browsing) this.visit(event.target.value)
  }

  restore(event) {
    this.browsing = false
    if (!this.leaving) event.target.value = this.current(event.target)
  }

  current(select) {
    return [...select.options].find((option) => option.defaultSelected)?.value ?? select.options[0]?.value
  }

  visit(url) {
    if (this.leaving) return

    this.leaving = true
    if (window.Turbo) window.Turbo.visit(url)
    else window.location.assign(url)
  }

  normalize(text) {
    return text.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim()
  }
}
