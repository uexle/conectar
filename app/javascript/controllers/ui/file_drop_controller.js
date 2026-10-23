import { Controller } from "@hotwired/stimulus"

// Drag-and-drop on top of a native file input: the dragging state, the dropped file going into the
// input, and the chosen file name. Without this controller the label still opens the picker.
export default class extends Controller {
  static targets = ["input", "area", "chosen"]

  over(event) {
    if (this.inputTarget.disabled) return

    event.preventDefault()
    this.areaTarget.toggleAttribute("data-dragging", true)
  }

  leave(event) {
    if (this.areaTarget.contains(event.relatedTarget)) return

    this.areaTarget.removeAttribute("data-dragging")
  }

  drop(event) {
    if (this.inputTarget.disabled) return

    event.preventDefault()
    this.areaTarget.removeAttribute("data-dragging")
    const file = event.dataTransfer.files[0]
    if (!file) return

    const transfer = new DataTransfer()
    transfer.items.add(file)
    this.inputTarget.files = transfer.files
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
  }

  change() {
    this.chosenTarget.textContent = this.inputTarget.files[0]?.name || ""
  }
}
