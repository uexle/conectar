import { Controller } from "@hotwired/stimulus"

const THEMES = { light: "conectar", dark: "conectar-dark" }

export default class extends Controller {
  apply() {
    const theme = THEMES[this.element.value]
    if (theme) {
      document.documentElement.setAttribute("data-theme", theme)
    } else {
      document.documentElement.removeAttribute("data-theme")
    }
    this.element.form.requestSubmit()
  }
}
