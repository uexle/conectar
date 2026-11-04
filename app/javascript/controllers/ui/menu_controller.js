import { Controller } from "@hotwired/stimulus"

const ITEMS = "[role='menuitem']:not([aria-disabled='true'])"

// Keyboard for a role="menu" panel: the focus moves between the items, the panel closes on Tab and
// after an item is chosen. Esc, outside click and the focus return are the popover's own.
export default class extends Controller {
  static targets = [ "panel" ]
  static values = { open: Boolean }
  #last = false
  #skip = false

  connect() {
    // The catalog opens the menu at load; the focus stays where it is.
    this.#skip = this.openValue
  }

  // keydown on the trigger
  trigger(event) {
    if (!event.target.closest(`[popovertarget="${this.panelTarget.id}"]`)) return
    if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return

    event.preventDefault()
    this.#last = event.key === "ArrowUp"
    if (this.panelTarget.matches(":popover-open")) this.#focusEdge()
    else this.panelTarget.showPopover()
  }

  opened(event) {
    if (event.newState !== "open") return
    if (this.#skip) {
      this.#skip = false
      return
    }

    this.#focusEdge()
    this.#last = false
  }

  keydown(event) {
    const items = this.#items
    const index = items.indexOf(document.activeElement)
    switch (event.key) {
      case "ArrowDown":
        event.preventDefault()
        items[(index + 1) % items.length]?.focus()
        break
      case "ArrowUp":
        event.preventDefault()
        items[(index - 1 + items.length) % items.length]?.focus()
        break
      case "Home":
        event.preventDefault()
        items[0]?.focus()
        break
      case "End":
        event.preventDefault()
        items.at(-1)?.focus()
        break
      case "Tab":
        this.panelTarget.hidePopover()
        break
      case " ":
        if (event.target.matches("a")) {
          event.preventDefault()
          event.target.click()
        }
        break
    }
  }

  choose(event) {
    const item = event.target.closest("[role='menuitem']")
    if (!item) return
    if (item.getAttribute("aria-disabled") === "true") return event.preventDefault()

    this.panelTarget.hidePopover()
  }

  get #items() {
    return Array.from(this.panelTarget.querySelectorAll(ITEMS))
  }

  #focusEdge() {
    const items = this.#items
    ;(this.#last ? items.at(-1) : items[0])?.focus()
  }
}
