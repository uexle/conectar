import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["select", "dot", "json"]

  connect() {
    this.refresh()
  }

  refresh() {
    this.selectTarget.disabled = false
    if (!this.status) return

    this.selectTarget.value = this.status
    this.#render()
  }

  change() {
    this.status = this.selectTarget.value
    this.#render()
    this.animation?.cancel()
    if (!matchMedia("(prefers-reduced-motion: reduce)").matches) {
      const cell = this.selectTarget.closest("td")
      const style = getComputedStyle(cell)
      this.animation = cell.animate(
        [{ backgroundColor: style.getPropertyValue("--ui-brand") }, { backgroundColor: style.backgroundColor }],
        { duration: 1200, easing: "ease-out" }
      )
    }
  }

  #render() {
    const json = JSON.parse(this.jsonTarget.textContent)
    json.data.status = this.status
    this.jsonTarget.textContent = JSON.stringify(json, null, 2)

    const dot = this.dotTarget
    const options = [...this.selectTarget.options]
    dot.classList.remove(...new Set(options.map((option) => option.dataset.tone)))
    dot.classList.add(this.selectTarget.selectedOptions[0].dataset.tone)
  }
}
