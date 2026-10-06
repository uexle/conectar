import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "frame", "form", "createTemplate" ]
  static values = { autoOpen: { type: Boolean, default: false } }

  connect() {
    if (this.autoOpenValue) this.open()
  }

  open(event) {
    event?.preventDefault()
    if (!this.hasFrameTarget || this.frameTarget.open) return

    this.frameTarget.showModal()
  }

  openCreate(event) {
    event.preventDefault()
    if (this.hasFormTarget && this.hasCreateTemplateTarget) {
      this.formTarget.innerHTML = this.createTemplateTarget.innerHTML
    }
    this.frameTarget.showModal()
  }

  close() {
    this.frameTarget.close()
  }

  clearOnClose() {
    if (this.hasFormTarget) this.formTarget.innerHTML = ""
  }
}
