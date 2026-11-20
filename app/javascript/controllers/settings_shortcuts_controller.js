import { Controller } from "@hotwired/stimulus"

// A settings form only handles a key from within itself. Its reset defaults are the values
// the server rendered, including after a Turbo response replaces or morphs the form.
export default class extends Controller {
  shortcut(event) {
    if (event.defaultPrevented || event.isComposing || event.altKey || event.shiftKey) return
    const modified = event.metaKey || event.ctrlKey
    const save = modified && event.key.toLowerCase() === "s"
    const discard = !modified && event.key === "Escape"
    if (!save && !discard) return

    if (document.querySelector("dialog[open], [popover]:popover-open")) return
    if (Array.from(document.querySelectorAll("[role=combobox][aria-expanded=true]")).some((input) => input.checkVisibility())) return

    const form = this.element
    if (save) {
      const submitter = Array.from(form.elements).find((control) =>
        control.type === "submit" && !control.matches(":disabled") && control.checkVisibility()
      )
      if (!submitter) return

      event.preventDefault()
      if (!event.repeat) form.requestSubmit(submitter)
    } else if (Array.from(form.elements).some(changed)) {
      event.preventDefault()
      form.reset()
    }
  }
}

function changed(control) {
  if (control.matches(":disabled, [readonly]")) return false
  if (control.type === "checkbox" || control.type === "radio") return control.checked !== control.defaultChecked
  if (control.type === "select-one") {
    const defaults = Array.from(control.options).filter((option) => option.defaultSelected)
    return control.options[control.selectedIndex] !== (defaults.at(-1) || control.options[0])
  }
  if (control.type === "select-multiple") {
    return Array.from(control.options).some((option) => option.selected !== option.defaultSelected)
  }
  return control.matches("input:not([type=hidden]), textarea") && control.value !== control.defaultValue
}
