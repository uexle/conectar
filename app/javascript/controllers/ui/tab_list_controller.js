import { Controller } from "@hotwired/stimulus"

// Real tabs (Ui::TabList): one tab in the Tab order; ← → Home End move and select. Tells the owner
// which one is chosen with `ui--tab-list:change` ({ key, value }); showing it is the owner's job.
export default class extends Controller {
  static targets = ["tab"]
  static values = { key: String }

  select(event) {
    this.activate(event.currentTarget)
  }

  navigate(event) {
    const tabs = this.tabTargets
    const index = tabs.indexOf(document.activeElement)
    if (index < 0) return

    const next = { ArrowRight: index + 1, ArrowLeft: index - 1, Home: 0, End: tabs.length - 1 }[event.key]
    if (next === undefined) return

    event.preventDefault()
    const tab = tabs[(next + tabs.length) % tabs.length]
    tab.focus()
    this.activate(tab)
  }

  activate(tab) {
    this.tabTargets.forEach((each) => {
      const selected = each === tab
      each.setAttribute("aria-selected", String(selected))
      each.tabIndex = selected ? 0 : -1
    })
    tab.scrollIntoView({ block: "nearest", inline: "nearest" })
    this.dispatch("change", { detail: { key: this.keyValue, value: tab.dataset.value } })
  }
}
