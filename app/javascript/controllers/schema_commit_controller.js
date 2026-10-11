import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "form", "save", "publish" ]
  static values = { unpublished: { type: Boolean, default: false } }

  connect() {
    this.initial = this.#serialized()
    this.sync()
  }

  sync() {
    const publish = !this.#dirty() && this.unpublishedValue
    if (this.hasSaveTarget) this.saveTarget.hidden = publish
    if (this.hasPublishTarget) this.publishTarget.hidden = !publish
  }

  #dirty() {
    return this.#serialized() !== this.initial
  }

  #serialized() {
    if (!this.hasFormTarget) return ""

    const data = new FormData(this.formTarget)
    data.delete("authenticity_token")
    data.delete("_method")
    return Array.from(data.entries()).map(([ key, value ]) => `${key}=${value}`).join("&")
  }
}
