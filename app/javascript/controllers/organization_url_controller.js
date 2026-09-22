import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "slug", "preview" ]
  static values = {
    template: String,
    placeholder: String
  }

  connect() {
    this.update()
  }

  update() {
    if (!this.hasPreviewTarget || !this.hasSlugTarget) return

    const slug = (this.slugTarget.value || this.placeholderValue).trim().toLowerCase()
    this.previewTarget.textContent = this.templateValue.replaceAll("{slug}", slug)
  }
}
