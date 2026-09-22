import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "frame" ]

  connect() {
    if (this.frameTarget.dataset.open === "true") this.open()
  }

  open() {
    this.frameTarget.showModal()
  }
}
