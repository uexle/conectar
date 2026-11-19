import { Controller } from "@hotwired/stimulus"

const THEMES = { light: "conectar", dark: "conectar-dark" }

// The public frame's theme and language forms. Turbo sends them and morphs the page in place
// (turbo_refreshes_with in layouts/public), so the scroll stays; without JS they post and the page
// comes back. The theme shows at once and the focus goes to the button now on screen (the pressed
// one hides with its theme). Turbo disables the pressed button while it sends, which drops the
// focus: it goes back when the answer arrives.
export default class extends Controller {
  submit({ submitter }) {
    this.pressed = document.activeElement === submitter ? submitter : null

    const theme = THEMES[submitter?.name === "appearance" && submitter.value]
    if (!theme) return

    document.documentElement.setAttribute("data-theme", theme)
    if (this.pressed) this.pressed = [ ...this.element.querySelectorAll("button[name=appearance]") ].find((button) => button.checkVisibility())
    this.pressed?.focus()
  }

  sent() {
    if (this.pressed?.isConnected && document.activeElement === document.body) this.pressed.focus()
    this.pressed = null
  }
}
