import { Controller } from "@hotwired/stimulus"
import { pageCommands } from "commands"

const SEQUENCE = 1000
const FIELD = "input, textarea, select, [contenteditable]:not([contenteditable=false])"

// The shell's single keys on the three hosts (docs/reference/keyboard.md): / opens the palette, G and a
// letter within a second follows the palette's Go to row with that letter (only the destinations the
// person sees are rendered), and a letter presses the one visible action of the page that declares it
// (ChromeHelper#command_attributes; two visible with one key: none). A single key only acts outside a
// field, with no modifier, with no dialog or popover open and outside a composition; everything else
// stays with the field, the browser and the screen reader. The keys of one screen (↑ ↓, Esc, ⌘ S…)
// live in that screen's controller.
export default class extends Controller {
  #sequence = null

  disconnect() {
    this.#stop()
  }

  press(event) {
    if (!this.#free(event)) return this.#stop()

    const key = event.key.toLowerCase()
    if (this.#sequence) {
      this.#stop()
      const destination = this.element.querySelector(`[data-go-key="${CSS.escape(key.toUpperCase())}"]`)
      if (!destination) return

      event.preventDefault()
      destination.click()
    } else if (event.key === "/") {
      event.preventDefault()
      this.dispatch("palette")
    } else if (key === "g") {
      this.#sequence = setTimeout(() => this.#stop(), SEQUENCE)
    } else if (/^[a-z]$/.test(key)) {
      const actions = pageCommands().filter((element) => element.dataset.commandShortcut?.toLowerCase() === key)
      if (actions.length !== 1) return

      event.preventDefault()
      actions[0].click()
    }
  }

  // "/" may need Shift on some layouts and means nothing else with it; a letter with Shift is not its key.
  #free(event) {
    if (event.defaultPrevented || event.isComposing || event.keyCode === 229 || event.repeat) return false
    if (event.metaKey || event.ctrlKey || event.altKey || (event.shiftKey && event.key !== "/")) return false
    if (event.target.closest?.(FIELD) || event.target.isContentEditable) return false

    return !document.querySelector("dialog[open], [popover]:popover-open")
  }

  #stop() {
    clearTimeout(this.#sequence)
    this.#sequence = null
  }
}
