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
  #statusTl = null
  #cycleTimer = null
  #cycleIndex = 2
  #onScroll = null
  #mqNarrow = null
  #mqMotion = null
  #onMq = null

  connect() {
    this.#bindMedia()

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
    this.teardown()
  }

  // Public for turbo:before-cache (application.js)
  teardown() {
    this.#unbindEarlyScroll()
    this.#unbindMedia()
    this.#stopCycle()
    this.#statusTl?.kill()
    this.#statusTl = null
    this.#tl = null
    this.#ctx?.revert()
    this.#ctx = null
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

      // style.md: H1 mask ≤0.5 s wall-clock (duration + last stagger)
      if (lines.length) {
        this.#tl.to(lines, { yPercent: 0, duration: 0.4, stagger: 0.08 }, 0)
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
    const statuses = this.statusesValue
    if (!this.hasStatusTextTarget || statuses.length < 2) return

    // style.md: RM and <1024 → status without animated cycle
    if (this.#reducedMotion() || this.#narrow()) {
      this.#cycleIndex = Math.min(2, statuses.length - 1)
      this.statusTextTarget.textContent = statuses[this.#cycleIndex]
      this.statusTextTarget.style.opacity = ""
      this.statusTextTarget.style.visibility = ""
      return
    }

    this.#cycleTimer = window.setInterval(() => this.#advanceStatus(), this.intervalValue)
  }

  #advanceStatus() {
    const statuses = this.statusesValue
    if (!this.hasStatusTextTarget || !statuses.length) return
    if (this.#reducedMotion() || this.#narrow()) {
      this.#startCycle()
      return
    }

    this.#cycleIndex = (this.#cycleIndex + 1) % statuses.length
    const next = statuses[this.#cycleIndex]
    const el = this.statusTextTarget

    if (!this.#ctx) this.#ctx = gsap.context(() => {}, this.element)

    this.#statusTl?.kill()
    this.#statusTl = gsap.timeline({
      onComplete: () => { this.#statusTl = null }
    })
      .to(el, { autoAlpha: 0, duration: 0.12 })
      .add(() => { el.textContent = next })
      .to(el, { autoAlpha: 1, duration: 0.18 })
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

  #bindMedia() {
    this.#mqNarrow = window.matchMedia("(max-width: 1023px)")
    this.#mqMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
    this.#onMq = () => {
      if (this.element.classList.contains("is-hero-done")) this.#startCycle()
    }
    this.#mqNarrow.addEventListener?.("change", this.#onMq)
    this.#mqMotion.addEventListener?.("change", this.#onMq)
  }

  #unbindMedia() {
    if (this.#onMq) {
      this.#mqNarrow?.removeEventListener?.("change", this.#onMq)
      this.#mqMotion?.removeEventListener?.("change", this.#onMq)
    }
    this.#onMq = null
    this.#mqNarrow = null
    this.#mqMotion = null
  }

  #paintEnd() {
    this.lineTargets.forEach((el) => {
      el.style.transform = ""
      el.style.opacity = ""
      el.style.visibility = ""
    })
    const statuses = this.statusesValue
    if (this.hasStatusTextTarget && statuses.length) {
      this.#cycleIndex = Math.min(2, statuses.length - 1)
      this.statusTextTarget.textContent = statuses[this.#cycleIndex]
      this.statusTextTarget.style.opacity = ""
      this.statusTextTarget.style.visibility = ""
    }
  }

  #reducedMotion() {
    return this.#mqMotion?.matches ?? window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  #narrow() {
    return this.#mqNarrow?.matches ?? window.matchMedia("(max-width: 1023px)").matches
  }
}
