import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "button", "spinner" ]

  start() {
    this.buttonTargets.forEach((button) => {
      button.disabled = true
      button.setAttribute("aria-busy", "true")
    })
    this.spinnerTargets.forEach((spinner) => spinner.classList.remove("hidden"))
  }

  stop(event) {
    this.buttonTargets.forEach((button) => {
      button.disabled = false
      button.removeAttribute("aria-busy")
    })
    this.spinnerTargets.forEach((spinner) => spinner.classList.add("hidden"))

    if (event.detail?.success) {
      this.element.querySelectorAll("input[type=password]").forEach((input) => { input.value = "" })
    }
  }
}
