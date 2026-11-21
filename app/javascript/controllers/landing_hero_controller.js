import { Controller } from "@hotwired/stimulus"

const HOLD_MS = 6500

export default class extends Controller {
  static targets = ["heading", "copy", "text"]
  static values = { copies: Array }

  connect() {
    this.motion = matchMedia("(prefers-reduced-motion: reduce)")
    this.updateMotion = () => this.refresh()
    this.motion.addEventListener("change", this.updateMotion)
    this.index ??= 0

    const deadline = this.element.dataset.headlineDeadline
    const initial = !this.headingTarget.hasAttribute("data-headline-ready") && !this.motion.matches &&
      (!deadline || performance.now() < Number(deadline))
    this.refresh()
    delete this.element.dataset.headlinePending
    this.headingTarget.dataset.headlineReady = ""
    if (initial) this.#type("", false)

    this.observer = new IntersectionObserver(([entry]) => {
      this.visible = entry.isIntersecting
      this.schedule()
    })
    this.observer.observe(this.headingTarget)
  }

  disconnect() {
    this.observer.disconnect()
    this.motion.removeEventListener("change", this.updateMotion)
    clearTimeout(this.timer)
    clearTimeout(this.rotation)
  }

  refresh() {
    if (this.motion.matches) this.index = 0
    this.#showStatic()
  }

  schedule() {
    clearTimeout(this.rotation)
    if (this.typing && (this.visible === false || document.hidden)) {
      this.#showStatic()
      return
    }
    if (!this.visible || document.hidden || this.paused || this.motion.matches || this.typing) return

    this.rotation = setTimeout(() => {
      this.index = (this.index + 1) % this.copiesValue.length
      this.#type(this.displayed, true)
    }, HOLD_MS)
  }

  pause() {
    this.paused = true
    this.#showStatic()
  }

  #showStatic() {
    clearTimeout(this.timer)
    this.displayed = this.copiesValue[this.index]
    this.typing = false
    this.copyTargets.forEach((copy, index) => { copy.hidden = index !== this.index })
    this.textTarget.hidden = true
    delete this.headingTarget.dataset.headlineAnimated
    this.schedule()
  }

  #type(current, deleting) {
    const destination = this.copiesValue[this.index]
    if (current === destination && !deleting) {
      this.#showStatic()
      return
    }

    if (!current.length) deleting = false
    this.#render(current)
    const characters = Array.from(deleting ? current : destination)
    const length = Array.from(current).length
    const next = characters.slice(0, length + (deleting ? -1 : 1)).join("")
    const delay = deleting ? 25 + Math.random() * 10 : 45 + Math.random() * 15
    this.timer = setTimeout(() => this.#type(next, deleting), delay)
  }

  #render(text) {
    this.displayed = text
    if (!this.typing) {
      this.typing = true
      this.headingTarget.dataset.headlineAnimated = ""
      this.textTarget.hidden = false
    }

    const words = text.split(" ")
    const cursor = document.createElement("span")
    cursor.className = "landing-composition-headline whitespace-nowrap"
    cursor.textContent = words.splice(-2).join(" ")
    this.textTarget.replaceChildren(words.length ? words.join(" ") + " " : "", cursor)
  }
}
