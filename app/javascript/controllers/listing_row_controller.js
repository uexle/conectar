import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { url: String }

  open(event) {
    if (!this.hasUrlValue || this.urlValue === "") return
    if (event.type === "keydown") {
      if (event.key !== "Enter" && event.key !== " ") return
      if (event.target !== this.element) return
      event.preventDefault()
    } else if (event.target.closest("a, button, dialog, label, input, select, textarea, [popover]")) {
      return
    }

    // A row whose link opens the record in a frame (the record panel) clicks that link, so the
    // frame, the address and the history behave as for the link itself.
    const link = this.element.querySelector("a[data-turbo-frame]")
    if (link) link.click()
    else Turbo.visit(this.urlValue)
  }

  openDestroy(event) {
    event.preventDefault()
    event.stopPropagation()
    this.element.querySelector("[data-listing-destroy]")?.click()
  }
}
