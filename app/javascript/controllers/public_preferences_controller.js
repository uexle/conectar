import { Controller } from "@hotwired/stimulus"

const THEMES = { light: "conectar", dark: "conectar-dark" }

// The public frame's theme and language forms. Turbo sends them and morphs the page in place
// (turbo_refreshes_with in layouts/public), so the scroll stays; without JS they post and the page
// comes back. The theme shows at once and the focus goes to the button now on screen (the pressed
// one hides with its theme). Turbo disables the pressed button while it sends, which drops the
// focus: it goes back when the answer arrives. A send that fails (422, an expired token, no network)
// puts the theme from before back and a toast says so; the language only changes with the answer.
export default class extends Controller {
  static targets = ["failed"]

  submit({ submitter }) {
    this.pressed = document.activeElement === submitter ? submitter : null
    this.theme = undefined

    const theme = THEMES[submitter?.name === "appearance" && submitter.value]
    if (!theme) return

    this.theme = document.documentElement.getAttribute("data-theme")
    document.documentElement.setAttribute("data-theme", theme)
    this.#focusShown()
  }

  sent({ detail }) {
    if (!detail.success) this.#undo()
    if (this.pressed?.isConnected && document.activeElement === document.body) this.pressed.focus()
    this.pressed = null
    this.theme = undefined
  }

  #undo() {
    if (this.theme !== undefined) {
      if (this.theme === null) document.documentElement.removeAttribute("data-theme")
      else document.documentElement.setAttribute("data-theme", this.theme)
      this.#focusShown()
    }
    const region = document.getElementById("toasts")
    if (region && this.hasFailedTarget) region.append(this.failedTarget.content.cloneNode(true))
  }

  // The theme button on screen now, if the pressed one had the focus.
  #focusShown() {
    if (!this.pressed) return
    this.pressed = [ ...this.element.querySelectorAll("button[name=appearance]") ].find((button) => button.checkVisibility())
    this.pressed?.focus()
  }
}
