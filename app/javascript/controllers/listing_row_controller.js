import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { url: String }

  open(event) {
    if (event.target.closest("a, button, dialog, label, input, select, textarea")) return

    Turbo.visit(this.urlValue)
  }
}
