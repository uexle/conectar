import { Controller } from "@hotwired/stimulus"
import { writeCookie } from "sidebar_state"

// Hides a block for good on this host: writes a host-only cookie the server reads on the next
// render (the home's first steps) and takes the block out of the page now.
export default class extends Controller {
  static values = { cookie: String }

  dismiss() {
    writeCookie(this.cookieValue, "1")
    this.element.remove()
  }
}
