import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "frame" ]

  open() {
    this.frameTarget.showModal()
  }
}
