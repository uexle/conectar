import { Controller } from "@hotwired/stimulus"

// Client-side filter for Formable::RelationList rows.
export default class extends Controller {
  static targets = [ "query", "item", "empty" ]

  filter() {
    const q = this.hasQueryTarget ? this.queryTarget.value.trim().toLowerCase() : ""
    let visible = 0

    this.itemTargets.forEach((el) => {
      const match = !q || (el.dataset.search || "").includes(q)
      el.hidden = !match
      if (match) visible += 1
    })

    if (this.hasEmptyTarget) {
      this.emptyTarget.hidden = visible > 0
    }
  }
}
