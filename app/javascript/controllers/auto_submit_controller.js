import { Controller } from "@hotwired/stimulus"

// `submit()` for a field that sends its form on change. With `immediate`, a form that only
// forwards (the Google entry at the apex) sends itself on load; the button stays for no-JS.
export default class extends Controller {
  static values = { immediate: Boolean }

  connect() {
    if (this.immediateValue) this.element.requestSubmit()
  }

  submit() {
    this.element.requestSubmit()
  }
}
