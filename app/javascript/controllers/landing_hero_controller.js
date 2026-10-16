import { Controller } from "@hotwired/stimulus"
import gsap from "gsap"

// Hero intro: H1 line-mask + status cycle + LED. No ScrollTrigger.
export default class extends Controller {
  static targets = [ "line", "statusText" ]
  static values = {
    statuses: { type: Array, default: [] },
    interval: { type: Number, default: 2800 }
  }

  #ctx = null
  #tl = null
  #cycleTimer = null
  #cycleIndex = 2
  #onScroll = null
  #statuses = []

  connect() {
    this.#statuses = this.#resolveStatuses()

    if (this.element.classList.contains("is-hero-done")) {
      this.#paintEnd()
      this.#startCycle()
      return
    }

    if (this.#reducedMotion() || this.#narrow()) {
      this.#paintEnd()
      this.element.classList.add("is-hero-done")
      this.#startCycle()
      return
    }

    this.#playIntro()
  }

  disconnect() {
    this.#teardown()
  }

  #resolveStatuses() {
    if (this.statusesValue?.length) return this.statusesValue

    const node = this.hasStatusTextTarget ? this.statusTextTarget : null
    const raw = node?.dataset?.statuses
    if (raw) {
      try { return JSON.parse(raw) } catch { /* fall through */ }
    }
    return [ "Draft", "Modeling", "Published", "API live" ]
  }

  #playIntro() {
    this.#ctx = gsap.context(() => {
      const lines = this.lineTargets
      if (lines.length) gsap.set(lines, { yPercent: 110 })

      this.#tl = gsap.timeline({
        defaults: { ease: "power3.out" },
        onComplete: () => {
          this.element.classList.add("is-hero-done")
          this.#unbindEarlyScroll()
          this.#startCycle()
        }
      })

      if (lines.length) {
        this.#tl.to(lines, { yPercent: 0, duration: 0.45, stagger: 0.1 }, 0)
      }
    }, this.element)

    this.#onScroll = () => this.#finishIntro()
    window.addEventListener("scroll", this.#onScroll, { passive: true })
  }

  #finishIntro() {
    if (!this.#tl || this.element.classList.contains("is-hero-done")) return
    this.#tl.progress(1)
    this.#paintEnd()
    this.element.classList.add("is-hero-done")
    this.#unbindEarlyScroll()
    this.#startCycle()
  }

  #startCycle() {
    this.#stopCycle()
    if (!this.hasStatusTextTarget || this.#statuses.length < 2) return

    // style.md: RM and <1024 → status without animated cycle
    if (this.#reducedMotion() || this.#narrow()) {
      this.#cycleIndex = Math.min(2, this.#statuses.length - 1)
      this.statusTextTarget.textContent = this.#statuses[this.#cycleIndex]
      return
    }

    this.#cycleTimer = window.setInterval(() => this.#advanceStatus(), this.intervalValue)
  }

  #advanceStatus() {
    if (!this.hasStatusTextTarget || !this.#statuses.length) return
    this.#cycleIndex = (this.#cycleIndex + 1) % this.#statuses.length
    const next = this.#statuses[this.#cycleIndex]
    const el = this.statusTextTarget

    if (!this.#ctx) this.#ctx = gsap.context(() => {}, this.element)

    this.#ctx.add(() => {
      gsap.to(el, {
        autoAlpha: 0,
        duration: 0.12,
        onComplete: () => {
          el.textContent = next
          gsap.to(el, { autoAlpha: 1, duration: 0.18 })
        }
      })
    })
  }

  #stopCycle() {
    if (this.#cycleTimer) {
      clearInterval(this.#cycleTimer)
      this.#cycleTimer = null
    }
  }

  #unbindEarlyScroll() {
    if (!this.#onScroll) return
    window.removeEventListener("scroll", this.#onScroll)
    this.#onScroll = null
  }

  #paintEnd() {
    this.lineTargets.forEach((el) => {
      el.style.transform = ""
      el.style.opacity = ""
      el.style.visibility = ""
    })
    if (this.hasStatusTextTarget && this.#statuses.length) {
      this.#cycleIndex = Math.min(2, this.#statuses.length - 1)
      this.statusTextTarget.textContent = this.#statuses[this.#cycleIndex]
      this.statusTextTarget.style.opacity = ""
      this.statusTextTarget.style.visibility = ""
    }
  }

  #teardown() {
    this.#unbindEarlyScroll()
    this.#stopCycle()
    this.#tl = null
    this.#ctx?.revert()
    this.#ctx = null
  }

  #reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  #narrow() {
    return window.matchMedia("(max-width: 1023px)").matches
  }
}
