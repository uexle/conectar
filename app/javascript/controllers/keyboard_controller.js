import { Controller } from "@hotwired/stimulus"
import { pageCommands } from "commands"

const SEQUENCE = 1000
const PRESS = 150
const FIELD = "input, textarea, select, [contenteditable]:not([contenteditable=false])"

// The shell's single keys on the three hosts (docs/reference/keyboard.md): / opens the palette, G and a
// letter within a second follows the palette's Go to row with that letter (only the destinations the
// person sees are rendered), and a letter presses the one visible action of the page that declares it
// (ChromeHelper#command_attributes; two visible with one key: none). A single key only acts outside a
// field, with no modifier, with no dialog or popover open and outside a composition; everything else
// stays with the field, the browser and the screen reader. The keys of one screen (↑ ↓, Esc, ⌘ S…)
// live in that screen's controller.
//
// G held keeps the sequence armed (its auto-repeat neither ends nor restarts it); the second for the
// letter starts when G comes up. Leaving the window or the tab, Esc and a key with a modifier end it.
//
// What the person sees: while G waits, the sidebar's items show their letter and the rest dims
// (`data-go-armed="sidebar"`); without a sidebar in view (narrow screen, rail) a chip at the foot lists
// the sequence (`data-go-armed="chip"`). What a key presses flashes for 150 ms (none with reduced
// motion), and the status region says it for a screen reader. A key with nothing to do only ends G.
// A tooltip is not a popover that holds the keys: the pointer resting on a button leaves them alone.
//
// With the account's "Keyboard shortcuts" off (ChromeHelper#single_keys?) AppShell does not wire
// `press`: no single key acts nor calls preventDefault, and nothing shows a single key.
export default class extends Controller {
  static targets = [ "status", "chip" ]
  static values = { going: String }

  #sequence = null
  #holding = false
  #linger = null

  disconnect() {
    this.#stop()
  }

  press(event) {
    if (event.repeat && this.#holding && event.key.toLowerCase() === "g") return
    if (!this.#free(event)) return this.#stop()

    const key = event.key.toLowerCase()
    if (this.#sequence) {
      const mode = this.element.dataset.goArmed
      this.#stop()
      const destination = this.element.querySelector(`[data-go-key="${CSS.escape(key.toUpperCase())}"]`)
      if (!destination) return

      event.preventDefault()
      if (this.#flash(this.#hint(mode, key.toUpperCase())) && mode === "chip") this.#hold(mode)
      this.#say(this.goingValue.replace("%{name}", this.#label(destination)))
      destination.click()
    } else if (event.key === "/") {
      event.preventDefault()
      this.dispatch("palette")
    } else if (key === "g") {
      this.#arm()
    } else if (/^[a-z]$/.test(key)) {
      const actions = pageCommands().filter((element) => element.dataset.commandShortcut?.toLowerCase() === key)
      if (actions.length !== 1) return

      event.preventDefault()
      this.#flash(actions[0])
      this.#say(actions[0].dataset.command)
      actions[0].click()
    }
  }

  // G comes up: the second for the letter starts now.
  release(event) {
    if (!this.#holding || event.key.toLowerCase() !== "g") return

    this.#holding = false
    this.#sequence = setTimeout(() => this.#stop(), SEQUENCE)
  }

  // The window lost focus or the tab was hidden: no key up will come.
  cancel(event) {
    if (event.type === "visibilitychange" && document.visibilityState === "visible") return

    this.#stop()
  }

  // "/" may need Shift on some layouts and means nothing else with it; a letter with Shift is not its key.
  #free(event) {
    if (event.defaultPrevented || event.isComposing || event.keyCode === 229 || event.repeat) return false
    if (event.metaKey || event.ctrlKey || event.altKey || (event.shiftKey && event.key !== "/")) return false
    if (event.target.closest?.(FIELD) || event.target.isContentEditable) return false

    return !document.querySelector("dialog[open], [popover]:popover-open:not([role=tooltip])")
  }

  // The chip stays the length of its entry's press, or the press would not be seen.
  #hold(mode) {
    this.element.dataset.goArmed = mode
    this.#linger = setTimeout(() => delete this.element.dataset.goArmed, PRESS)
  }

  #arm() {
    clearTimeout(this.#linger)
    const sidebar = document.getElementById("app-shell-sidebar")
    const docked = sidebar && sidebar.dataset.collapsed !== "true" && (!sidebar.checkVisibility || sidebar.checkVisibility())
    this.element.dataset.goArmed = docked ? "sidebar" : "chip"
    this.#holding = true
    this.#sequence = true
  }

  #stop() {
    clearTimeout(this.#sequence)
    clearTimeout(this.#linger)
    this.#sequence = null
    this.#holding = false
    delete this.element.dataset.goArmed
  }

  // What showed the letter: the sidebar's item (or the profile, for Account), or the chip's entry.
  #hint(mode, letter) {
    const scope = mode === "sidebar" ? document.getElementById("app-shell-sidebar") : this.hasChipTarget && this.chipTarget
    const hint = scope?.querySelector(`[data-go-hint="${CSS.escape(letter)}"]`)
    return hint?.closest("a, button") || hint
  }

  #label(destination) {
    return (destination.querySelector("[data-label]") || destination).textContent.trim()
  }

  // The press of the token's 120 ms hover-and-press motion, held 150 ms; the CSS of [data-key-pressed]
  // only exists without reduced motion, and the attribute is not set with it either.
  #flash(element) {
    if (!element || window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return false

    element.dataset.keyPressed = ""
    setTimeout(() => delete element.dataset.keyPressed, PRESS)
    return true
  }

  // Emptied first, so the same sentence twice is still read twice.
  #say(text) {
    if (!this.hasStatusTarget || !text) return

    this.statusTarget.textContent = ""
    requestAnimationFrame(() => { this.statusTarget.textContent = text })
  }
}
