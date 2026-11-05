import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "previous", "next", "edit", "cancel", "form", "submit" ]

  shortcut(event) {
    if (event.defaultPrevented || event.isComposing || event.altKey || event.shiftKey) return
    if (document.querySelector("dialog[open], [popover]:popover-open")) return
    if (event.target.closest?.("[role=combobox][aria-expanded=true]")) return

    if (event.metaKey || event.ctrlKey) {
      if (event.key.toLowerCase() !== "s" || !this.hasFormTarget) return
      event.preventDefault()
      if (!event.repeat && !this.submitTarget.disabled) this.formTarget.requestSubmit(this.submitTarget)
      return
    }

    if (event.repeat || event.target.closest?.("input, textarea, select, [contenteditable]:not([contenteditable=false])")) return

    const actions = {
      ArrowUp: this.hasPreviousTarget && this.previousTarget,
      ArrowDown: this.hasNextTarget && this.nextTarget,
      e: this.hasEditTarget && this.editTarget,
      Escape: this.cancelTarget
    }
    const link = actions[event.key]
    if (!(link instanceof HTMLAnchorElement)) return

    event.preventDefault()
    link.click()
  }
}
