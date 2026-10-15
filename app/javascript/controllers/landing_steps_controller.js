import { Controller } from "@hotwired/stimulus"
import gsap from "gsap"
import { ScrollTrigger } from "gsap/ScrollTrigger"

gsap.registerPlugin(ScrollTrigger)

const STAGES = [ "account", "environment", "publish", "api" ]
const RUNWAY_VH = 1.55
const PIN_GAP_PX = 16
const STAGE_LABELS = {
  account: "accountEnter",
  environment: "envEnter",
  publish: "publishEnter",
  api: "apiEnter"
}

// How-it-works pin+scrub. One GSAP timeline owns ghost paint; Stimulus owns stage a11y.
export default class extends Controller {
  static targets = [ "stage", "step" ]
  static outlets = [ "landing-demo" ]
  static values = {
    active: { type: String, default: "account" },
    stages: { type: Array, default: STAGES }
  }

  #ctx = null
  #trigger = null
  #timeline = null
  #seeking = false
  #seekTimer = null
  #onFonts = null

  connect() {
    this.#apply()
    this.#syncDemo(this.activeValue)
    this.#setupMotion()
  }

  disconnect() {
    this.teardown()
  }

  teardown() {
    clearTimeout(this.#seekTimer)
    this.#ctx?.revert()
    this.#ctx = null
    this.#trigger = null
    this.#timeline = null
    if (this.#onFonts) {
      document.fonts?.removeEventListener?.("loadingdone", this.#onFonts)
      this.#onFonts = null
    }
    this.#hideGhost()
    this.#setSeeking(false)
  }

  select({ params: { stage }, currentTarget }) {
    if (!this.stagesValue.includes(stage)) return
    if (stage === this.activeValue && stage !== "publish") {
      currentTarget?.focus?.({ preventScroll: true })
      return
    }

    const published = stage === "api" ? true : stage === "publish" ? false : undefined

    // Seek first with seeking locked so timeline callbacks do not double-render
    this.#setSeeking(true)
    this.#commitStage(stage, published)
    this.#seekToStage(stage)
    currentTarget?.focus?.({ preventScroll: true })
  }

  #setupMotion() {
    if (this.#reducedMotion() || !this.hasStageTarget) return

    this.#ctx = gsap.context(() => {
      const mm = gsap.matchMedia()

      mm.add("(prefers-reduced-motion: no-preference)", () => {
        const tl = gsap.timeline({
          scrollTrigger: {
            trigger: this.stageTarget,
            pin: true,
            scrub: 0.35,
            start: () => `top top+=${this.#pinOffsetPx()}px`,
            end: () => `+=${Math.round(window.innerHeight * RUNWAY_VH)}`,
            anticipatePin: 1,
            onLeave: () => this.#hideGhost(),
            onLeaveBack: () => this.#hideGhost()
          }
        })

        this.#timeline = tl
        this.#trigger = tl.scrollTrigger
        this.#buildChoreography(tl)

        this.#onFonts = () => ScrollTrigger.refresh()
        document.fonts?.addEventListener?.("loadingdone", this.#onFonts)
        requestAnimationFrame(() => ScrollTrigger.refresh())
      })
    }, this.element)
  }

  #buildChoreography(tl) {
    const ghostOk = this.#canShowGhost()
    const demo = this.hasLandingDemoOutlet ? this.landingDemoOutlet : null
    const ghost = demo?.hasGhostTarget ? demo.ghostTarget : null
    const pulse = demo?.hasGhostPulseTarget ? demo.ghostPulseTarget : null

    // --- account ---
    tl.addLabel("accountEnter")
    tl.call(() => {
      if (!this.#seeking) this.#commitStage("account", false)
      this.#showGhost(ghost)
    })

    if (ghostOk && ghost) {
      tl.set(ghost, { xPercent: -20, yPercent: -10, scale: 1, autoAlpha: 1 }, "accountEnter")
      this.#move(tl, ghost, "host", 0.01, "accountEnter")
      this.#move(tl, ghost, "accountCard", 0.7, ">")
      tl.to({}, { duration: 0.4 }, ">")

      tl.addLabel("accountNav")
      this.#move(tl, ghost, "navOrganization", 0.55, "accountNav")
      this.#click(tl, ghost, pulse, "accountClick")
      tl.to({}, { duration: 0.22 }, ">")
    } else {
      tl.to({}, { duration: 1.1 })
    }

    // --- environment ---
    tl.addLabel("envEnter")
    tl.call(() => { if (!this.#seeking) this.#commitStage("environment", false) })

    if (ghostOk && ghost) {
      this.#move(tl, ghost, "envName", 0.5, "envEnter")
      tl.to({}, { duration: 0.25 }, ">")
      this.#move(tl, ghost, "envSlug", 0.4, ">")
      tl.to({}, { duration: 0.2 }, ">")
      this.#move(tl, ghost, "envSubmit", 0.45, ">")
      this.#click(tl, ghost, pulse, "envClick")
      tl.to({}, { duration: 0.28 }, ">")
    } else {
      tl.to({}, { duration: 1.1 })
    }

    // --- site cross: portal → tenant host (clear handoff between beats 2 and 3) ---
    tl.addLabel("siteCross")
    if (ghostOk && ghost) {
      this.#move(tl, ghost, "host", 0.45, "siteCross")
      this.#click(tl, ghost, pulse, "siteCrossClick")
    }
    tl.call(() => {
      if (this.#seeking) return
      if (this.hasLandingDemoOutlet) this.landingDemoOutlet.beginSiteCross()
    })
    tl.to({}, { duration: 0.22 }, ">")
    tl.call(() => {
      if (!this.#seeking) this.#commitStage("publish", false)
    })
    tl.to({}, { duration: 0.18 }, ">")
    tl.call(() => {
      if (this.hasLandingDemoOutlet) this.landingDemoOutlet.endSiteCross()
    })

    // --- publish ---
    tl.addLabel("publishEnter")
    tl.call(() => { if (!this.#seeking) this.#commitStage("publish", false) })

    if (ghostOk && ghost) {
      tl.to({}, { duration: 0.08 }, "publishEnter")
      this.#move(tl, ghost, "publish", 0.55, ">")
      tl.to({}, { duration: 0.24 }, ">")
      this.#click(tl, ghost, pulse, "publishClick")
      tl.call(() => { if (!this.#seeking) this.#commitStage("publish", true) })
      tl.to({}, { duration: 0.36 }, ">")
    } else {
      tl.to({}, { duration: 0.5 })
      tl.call(() => { if (!this.#seeking) this.#commitStage("publish", true) })
      tl.to({}, { duration: 0.5 })
    }

    // --- api (no app sidebar — external surface) ---
    tl.addLabel("apiEnter")
    tl.call(() => { if (!this.#seeking) this.#commitStage("api", true) })

    if (ghostOk && ghost) {
      tl.to({}, { duration: 0.08 }, "apiEnter")
      this.#move(tl, ghost, "apiTab", 0.5, ">")
      this.#click(tl, ghost, pulse, "apiClick")
      tl.to({}, { duration: 0.45 }, ">")
      tl.to(ghost, { autoAlpha: 0, duration: 0.25 }, ">")
    } else {
      tl.to({}, { duration: 1.1 })
    }
  }

  #move(tl, ghost, name, duration, position) {
    tl.to(ghost, {
      x: () => this.#point(name)?.x ?? this.#point("host")?.x ?? 40,
      y: () => this.#point(name)?.y ?? this.#point("host")?.y ?? 40,
      duration,
      ease: "power2.out"
    }, position)
  }

  #click(tl, ghost, pulse, label) {
    tl.addLabel(label)
    if (pulse) {
      tl.set(pulse, { scale: 0.2, opacity: 0.55 }, label)
      tl.to(pulse, { scale: 2.8, opacity: 0, duration: 0.45, ease: "power2.out" }, label)
    }
    tl.to(ghost, { scale: 0.88, duration: 0.08, ease: "power2.out" }, label)
    tl.to(ghost, { scale: 1, duration: 0.16, ease: "back.out(2.2)" }, `${label}+=0.09`)
  }

  #showGhost(ghost) {
    if (!ghost || !this.#canShowGhost()) return
    if (this.hasLandingDemoOutlet && this.landingDemoOutlet.userDriving) return
    ghost.classList.remove("hidden")
    ghost.classList.add("is-visible")
  }

  #point(name) {
    if (!this.hasLandingDemoOutlet) return null
    return this.landingDemoOutlet.cursorOffset(name)
  }

  #canShowGhost() {
    return window.matchMedia("(min-width: 1024px)").matches &&
      window.matchMedia("(pointer: fine)").matches &&
      window.matchMedia("(hover: hover)").matches &&
      !this.#reducedMotion()
  }

  #hideGhost() {
    if (!this.hasLandingDemoOutlet) return
    const demo = this.landingDemoOutlet
    if (demo.hasGhostTarget) {
      demo.ghostTarget.classList.add("hidden")
      demo.ghostTarget.classList.remove("is-visible")
      gsap.set(demo.ghostTarget, { autoAlpha: 0 })
    }
  }

  #commitStage(stage, published) {
    if (this.activeValue === stage) {
      // Still sync published flip within publish beat
      this.#syncDemo(stage, published)
      this.#apply()
      return
    }
    this.activeValue = stage
    this.#apply()
    this.#syncDemo(stage, published)
  }

  #seekToStage(stage) {
    if (!this.#trigger || this.#reducedMotion()) {
      this.#setSeeking(false)
      return
    }

    const label = STAGE_LABELS[stage]
    let progress = 0.5

    if (this.#timeline && label && this.#timeline.labels[label] != null) {
      const dur = this.#timeline.duration() || 1
      progress = this.#timeline.labels[label] / dur
      if (stage === "publish") {
        const click = this.#timeline.labels.publishClick
        if (click != null) progress = Math.min(0.95, (click / dur) * 0.9)
      }
    } else {
      const index = this.stagesValue.indexOf(stage)
      const n = this.stagesValue.length
      const within = stage === "publish" ? 0.25 : 0.5
      progress = (index + within) / n
    }

    this.#setSeeking(true)
    const top = this.#trigger.start + (this.#trigger.end - this.#trigger.start) * progress
    window.scrollTo({ top, behavior: "auto" })
    ScrollTrigger.update()

    clearTimeout(this.#seekTimer)
    this.#seekTimer = setTimeout(() => this.#setSeeking(false), 180)
  }

  #setSeeking(on) {
    this.#seeking = on
    this.element.classList.toggle("is-seeking", on)
    if (this.hasLandingDemoOutlet) this.landingDemoOutlet.setSeeking(on)
  }

  #syncDemo(stage, published) {
    if (!this.hasLandingDemoOutlet) return
    this.landingDemoOutlet.setStage({ params: { stage, published } })
  }

  #apply() {
    this.stepTargets.forEach((el) => {
      const on = el.dataset.landingStepsStageParam === this.activeValue
      const item = el.closest(".landing-step-item")
      if (el.classList.contains("is-active") === on &&
          (!item || item.classList.contains("is-active") === on)) {
        if (on) el.setAttribute("aria-current", "step")
        else el.removeAttribute("aria-current")
        return
      }
      el.classList.toggle("is-active", on)
      item?.classList.toggle("is-active", on)
      if (on) {
        el.setAttribute("aria-current", "step")
      } else {
        el.removeAttribute("aria-current")
      }
    })
  }

  #pinOffsetPx() {
    const header = document.querySelector("header")
    return (header?.offsetHeight || 56) + PIN_GAP_PX
  }

  #reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
