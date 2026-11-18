import { Controller } from "@hotwired/stimulus"

// Ui::GuideNav: the search hides the items whose label does not contain the text (accents and case
// do not count) and says so when none is left; the narrow select opens the chosen section.
export default class extends Controller {
  static targets = ["item", "group", "empty"]

  filter(event) {
    const query = this.normalize(event.target.value)
    this.itemTargets.forEach((item) => { item.hidden = !this.normalize(item.dataset.label).includes(query) })
    this.groupTargets.forEach((group) => {
      group.hidden = !group.querySelector("[data-ui--guide-nav-target=item]:not([hidden])")
    })
    this.emptyTarget.hidden = this.itemTargets.some((item) => !item.hidden)
  }

  go(event) {
    if (window.Turbo) window.Turbo.visit(event.target.value)
    else window.location.assign(event.target.value)
  }

  normalize(text) {
    return text.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim()
  }
}
