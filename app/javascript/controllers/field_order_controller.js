import { Controller } from "@hotwired/stimulus"

// The order of the fields in the builder. Dragging a field (or Alt+↑/↓ on its handle) moves it in
// the list at once and sends the whole order in one request; the status line announces the new
// position. When the server refuses or cannot be reached, the list goes back and a toast says so.
export default class extends Controller {
  static targets = ["list", "item", "status", "failed"]
  static values = { url: String, moved: String }
  #dragged = null
  #before = null

  start(event) {
    const item = event.target.closest?.("[data-field-order-target=item]")
    if (!item) return

    this.#dragged = item
    this.#before = this.#ids
    item.dataset.dragging = ""
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", item.dataset.id)
  }

  over(event) {
    if (!this.#dragged) return

    event.preventDefault()
    const item = event.target.closest?.("[data-field-order-target=item]")
    if (!item || item === this.#dragged) return

    const { top, height } = item.getBoundingClientRect()
    item.parentElement.insertBefore(this.#dragged, event.clientY < top + height / 2 ? item : item.nextSibling)
  }

  drop(event) {
    if (!this.#dragged) return

    event.preventDefault()
    const item = this.#dragged
    this.#finish()
    if (this.#ids.join() !== this.#before.join()) this.#save(item, this.#before)
  }

  // Dropped outside the list: nothing moved.
  end() {
    if (!this.#dragged) return

    this.#restore(this.#before)
    this.#finish()
  }

  key(event) {
    if (!event.altKey || !["ArrowUp", "ArrowDown"].includes(event.key)) return

    event.preventDefault()
    const item = event.currentTarget.closest("[data-field-order-target=item]")
    const sibling = event.key === "ArrowUp" ? item.previousElementSibling : item.nextElementSibling
    if (!sibling) return

    const before = this.#ids
    item.parentElement.insertBefore(item, event.key === "ArrowUp" ? sibling : sibling.nextSibling)
    event.currentTarget.focus()
    this.#save(item, before)
  }

  async #save(item, before) {
    this.#announce(item)
    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        headers: { "Content-Type": "application/json", Accept: "application/json", "X-CSRF-Token": this.#csrfToken },
        body: JSON.stringify({ attribute_ids: this.#ids })
      })
      if (!response.ok) throw new Error(`order refused: ${response.status}`)
    } catch {
      this.#restore(before)
      this.#toast()
    }
  }

  #finish() {
    if (this.#dragged) delete this.#dragged.dataset.dragging
    this.#dragged = null
  }

  #restore(ids) {
    const list = this.listTarget
    ids.forEach((id) => {
      const item = this.itemTargets.find((target) => target.dataset.id === id)
      if (item) list.appendChild(item)
    })
  }

  #announce(item) {
    if (!this.hasStatusTarget) return

    const items = this.itemTargets
    this.statusTarget.textContent = this.movedValue
      .replace("%{name}", item.dataset.name)
      .replace("%{position}", String(items.indexOf(item) + 1))
      .replace("%{count}", String(items.length))
  }

  #toast() {
    const region = document.getElementById("toasts")
    if (region && this.hasFailedTarget) region.append(this.failedTarget.content.cloneNode(true))
  }

  get #ids() {
    return this.itemTargets.map((item) => item.dataset.id)
  }

  get #csrfToken() {
    return document.querySelector("meta[name=csrf-token]")?.content ?? ""
  }
}
