import { Controller } from "@hotwired/stimulus"

// "Add a person": when the chosen groups change, reload the preview of what the person will do.
export default class extends Controller {
  static targets = ["frame"]
  static values = { url: String }

  refresh(event) {
    if (event.target.name !== "group_ids[]" || !this.hasFrameTarget) return

    const url = new URL(this.urlValue, window.location.href)
    new FormData(this.element).getAll("group_ids[]").filter(Boolean).forEach((id) => url.searchParams.append("group_ids[]", id))
    this.frameTarget.src = url.toString()
  }
}
