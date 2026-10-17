import { Controller } from "@hotwired/stimulus"
import gsap from "gsap"
import { ScrollTrigger } from "gsap/ScrollTrigger"

gsap.registerPlugin(ScrollTrigger)

const DEFAULT_STAGES = [ "account", "environment", "publish", "api" ]
const RUNWAY_VH_DESKTOP = 1.55
const RUNWAY_VH_MOBILE = 1.55
const PIN_GAP_DESKTOP_PX = 16
const PIN_GAP_MOBILE_PX = 4
const MOBILE_STEP_NAV_GAP_PX = 20
const SEEK_EPS = 0.02
const SEEK_SCROLL_MS = 1500
const SEEK_MAX_MS = 2400

// How-it-works pin+scrub. Timeline owns ghost motion; stage/fade are derived from
// playhead time (not tl.call) so scrub reverse maps to the previous beat cleanly.
export default class extends Controller {
  static targets = [ "stage", "step", "list" ]
  static outlets = [ "landing-demo" ]
  static values = {
    active: { type: String, default: "account" },
    stages: { type: Array, default: DEFAULT_STAGES }
  }

  #ctx = null
  #trigger = null
  #timeline = null
  #seeking = false
  #manualPublished = false
  #seekTimer = null
  #seekRaf = null
  #onFonts = null
  #crossing = false
  #slideIndex = 0
  #setupRaf = null
  #mqNarrow = null
  #mqMotion = null
  #mqDesktop = null
  #mqPointer = null
  #mqHover = null
  #onLayoutMq = null

  connect() {
    this.#bindMedia()
    this.#slideIndex = Math.max(0, this.#stages().indexOf(this.activeValue))
    this.#apply()
    this.#syncDemo(this.activeValue, false)
    this.#setupMotion()
  }

  disconnect() {
    this.teardown()
  }

  teardown() {
    this.#cancelSeek()
    if (this.#setupRaf != null) {
      cancelAnimationFrame(this.#setupRaf)
      this.#setupRaf = null
    }
    this.#clearStepSlide()
    this.#ctx?.revert()
    this.#ctx = null
    this.#trigger = null
    this.#timeline = null
    if (this.#onFonts) {
      document.fonts?.removeEventListener?.("loadingdone", this.#onFonts)
      this.#onFonts = null
    }
    this.#hideGhost()
    this.#setSiteCrossing(false)
    this.#unbindMedia()
    document.documentElement.style.removeProperty("--landing-pin-top")
  }

  #cancelSeek() {
    clearTimeout(this.#seekTimer)
    this.#seekTimer = null
    if (this.#seekRaf != null) {
      cancelAnimationFrame(this.#seekRaf)
      this.#seekRaf = null
    }
    this.#setSeeking(false)
  }

  select({ params: { stage }, currentTarget }) {
    this.goToStage(stage, { force: true })
    currentTarget?.focus?.({ preventScroll: true })
  }

  // Public API for the demo chrome / sidebar (back, forward, nav clicks)
  goToStage(stage, { force = false } = {}) {
    if (!this.#stages().includes(stage)) return
    if (!force && stage === this.activeValue && stage !== "publish") return

    if (!this.#trigger || this.#reducedMotion()) {
      this.#commitStage(stage, this.#publishedFor(stage))
      return
    }

    this.#seekToStage(stage)
  }

  markPublished() {
    this.#manualPublished = true
  }

  #setupMotion() {
    if (this.#reducedMotion() || !this.hasStageTarget) return

    this.#ctx = gsap.context(() => {
      const mm = gsap.matchMedia()

      const setup = (mobile) => {
        this.#syncPinTopVar()

        const tl = gsap.timeline({
          scrollTrigger: {
            trigger: this.stageTarget,
            pin: true,
            scrub: mobile ? 0.15 : 0.35,
            start: () => `top top+=${this.#pinStartOffsetPx()}px`,
            end: () => `+=${Math.round(window.innerHeight * this.#runwayVh())}`,
            invalidateOnRefresh: true,
            onRefresh: () => this.#syncPinTopVar(),
            onEnter: () => this.#syncFromTimeline(),
            onEnterBack: () => this.#syncFromTimeline(),
            onUpdate: () => this.#syncFromTimeline(),
            onLeave: () => {
              this.#hideGhost()
              this.#setSiteCrossing(false)
            },
            onLeaveBack: () => {
              this.#hideGhost()
              this.#setSiteCrossing(false)
            }
          }
        })

        this.#timeline = tl
        this.#trigger = tl.scrollTrigger
        this.#buildChoreography(tl)
        this.#syncFromTimeline()

        this.#onFonts = () => {
          this.#syncPinTopVar()
          ScrollTrigger.refresh()
        }
        document.fonts?.addEventListener?.("loadingdone", this.#onFonts)
        this.#setupRaf = requestAnimationFrame(() => {
          this.#setupRaf = null
          if (!this.#ctx) return
          this.#syncPinTopVar()
          ScrollTrigger.refresh()
        })

        return () => {
          this.#cancelSeek()
          if (this.#setupRaf != null) {
            cancelAnimationFrame(this.#setupRaf)
            this.#setupRaf = null
          }
          if (this.#onFonts) {
            document.fonts?.removeEventListener?.("loadingdone", this.#onFonts)
            this.#onFonts = null
          }
          this.#timeline = null
          this.#trigger = null
          this.#setSiteCrossing(false)
          this.#hideGhost()
        }
      }

      mm.add(
        {
          isMobile: "(max-width: 1023px)",
          isDesktop: "(min-width: 1024px)",
          reduceMotion: "(prefers-reduced-motion: reduce)"
        },
        (context) => {
          if (context.conditions.reduceMotion) return
          return setup(context.conditions.isMobile)
        }
      )
    }, this.element)
  }

  #buildChoreography(tl) {
    const ghostOk = this.#canShowGhost()
    const demo = this.hasLandingDemoOutlet ? this.landingDemoOutlet : null
    const ghost = demo?.hasGhostTarget ? demo.ghostTarget : null
    const pulse = demo?.hasGhostPulseTarget ? demo.ghostPulseTarget : null

    // --- account ---
    tl.addLabel("accountEnter")
    if (ghostOk && ghost) {
      tl.set(ghost, {
        x: () => this.#point("host")?.x ?? 40,
        y: () => this.#point("host")?.y ?? 40,
        xPercent: -20,
        yPercent: -10,
        scale: 1,
        autoAlpha: 1
      }, "accountEnter")
      this.#move(tl, ghost, "accountCard", 0.7, "accountEnter")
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
    if (ghostOk && ghost) {
      this.#move(tl, ghost, "envName", 0.5, "envEnter")
      tl.to({}, { duration: 0.25 }, ">")
      this.#move(tl, ghost, "envSlug", 0.4, ">")
      tl.to({}, { duration: 0.2 }, ">")
      this.#move(tl, ghost, "envSubmit", 0.45, ">")
      tl.addLabel("envSubmitReady")
      tl.to({}, { duration: 0.14 }, ">")
      this.#click(tl, ghost, pulse, "envClick")
      tl.to({}, { duration: 0.12 }, ">")
    } else {
      tl.to({}, { duration: 1.1 })
    }

    // --- site cross: begins after the create-environment click; stage flips at siteCrossSwap ---
    tl.addLabel("siteCross")
    tl.to({}, { duration: 0.22 }, ">")
    tl.addLabel("siteCrossSwap")
    tl.to({}, { duration: 0.18 }, ">")
    tl.addLabel("siteCrossEnd")

    // --- publish ---
    tl.addLabel("publishEnter")
    if (ghostOk && ghost) {
      tl.to({}, { duration: 0.08 }, "publishEnter")
      this.#move(tl, ghost, "publish", 0.55, ">")
      tl.to({}, { duration: 0.24 }, ">")
      this.#click(tl, ghost, pulse, "publishClick")
      tl.addLabel("publishArmed")
      tl.to({}, { duration: 0.36 }, ">")
    } else {
      tl.to({}, { duration: 0.5 })
      tl.addLabel("publishArmed")
      tl.to({}, { duration: 0.5 })
    }

    // --- api ---
    tl.addLabel("apiEnter")
    if (ghostOk && ghost) {
      tl.to({}, { duration: 0.08 }, "apiEnter")
      this.#move(tl, ghost, "apiTab", 0.5, ">")
      this.#click(tl, ghost, pulse, "apiClick")
      tl.to({}, { duration: 0.45 }, ">")
      tl.to(ghost, { autoAlpha: 0, duration: 0.25 }, ">")
      tl.to({}, { duration: 0.65 }, ">")
    } else {
      tl.to({}, { duration: 1.1 })
    }
  }

  // Map playhead → beat + published + cross fade. Works identically forward and reverse.
  #syncFromTimeline() {
    if (!this.#timeline) return

    const t = this.#timeline.time()
    const labels = this.#timeline.labels
    const organizationAt = labels.accountClick ?? labels.envEnter ?? 0
    const crossAt = labels.siteCross ?? organizationAt
    const crossSwap = labels.siteCrossSwap ?? labels.publishEnter ?? crossAt
    const crossEnd = labels.siteCrossEnd ?? labels.publishEnter ?? crossSwap
    const publishedAt = labels.publishArmed ?? labels.publishEnter ?? crossSwap
    const apiAt = labels.apiClick ?? labels.apiEnter ?? Number.POSITIVE_INFINITY

    let stage = "account"
    let published = false

    if (t >= apiAt) {
      stage = "api"
      published = true
    } else if (t >= crossSwap) {
      stage = "publish"
      published = t >= publishedAt
    } else if (t >= organizationAt) {
      stage = "environment"
    }

    if (stage !== "publish" && stage !== "api" && !this.#seeking) {
      this.#manualPublished = false
    }
    published ||= this.#manualPublished

    this.#setSiteCrossing(!this.#seeking && t >= crossAt && t < crossEnd)
    this.#commitStage(stage, published)

    if (stage !== "api") this.#showGhost()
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

  #showGhost() {
    if (!this.hasLandingDemoOutlet || !this.#canShowGhost()) return
    const demo = this.landingDemoOutlet
    if (demo.userDriving || !demo.hasGhostTarget) return
    const ghost = demo.ghostTarget
    ghost.classList.remove("hidden")
    ghost.classList.add("is-visible")
    gsap.set(ghost, { autoAlpha: 1 })
  }

  #point(name) {
    if (!this.hasLandingDemoOutlet) return null
    return this.landingDemoOutlet.cursorOffset(name)
  }

  #canShowGhost() {
    return Boolean(this.#mqDesktop?.matches) &&
      Boolean(this.#mqPointer?.matches) &&
      Boolean(this.#mqHover?.matches) &&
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
    const stageChanged = this.activeValue !== stage
    // published can flip inside the publish beat without changing the step card
    this.#syncDemo(stage, published)
    if (!stageChanged) return
    this.activeValue = stage
    this.#apply()
  }

  #setSiteCrossing(on) {
    if (this.#crossing === on) return
    this.#crossing = on
    if (!this.hasLandingDemoOutlet) return
    if (on) this.landingDemoOutlet.beginSiteCross()
    else this.landingDemoOutlet.endSiteCross()
  }

  // Midpoint inside the same windows #syncFromTimeline uses — not the label edge.
  // Numeric scrub lag + edge seeks made click N land in beat N-1 (GSAP: snap
  // animation.progress after scroll when scrub is a number).
  #progressForStage(stage) {
    const tl = this.#timeline
    if (!tl) {
      const stages = this.#stages()
      const index = Math.max(0, stages.indexOf(stage))
      const n = stages.length || 1
      return (index + 0.5) / n
    }

    const dur = tl.totalDuration() || tl.duration() || 1
    const L = tl.labels
    const t = (name, fallback) => (L[name] != null ? L[name] : fallback)

    // Card two stops at the create-environment button; its click advances to card three.
    const windows = {
      account: [ t("accountEnter", 0), t("accountClick", t("envEnter", dur * 0.25)) ],
      environment: [ t("accountClick", t("envEnter", dur * 0.25)), t("envSubmitReady", t("envClick", t("siteCrossSwap", t("publishEnter", dur * 0.5)))) ],
      publish: [
        t("siteCrossEnd", t("publishEnter", dur * 0.5)),
        t("publishArmed", t("apiEnter", dur * 0.75))
      ],
      api: [ t("apiClick", t("apiEnter", dur * 0.75)), dur ]
    }

    let [ start, end ] = windows[stage] || [ 0, dur ]
    if (!(end > start)) end = Math.min(dur, start + dur * 0.08)

    const target = {
      account: L.accountEnter,
      environment: L.envSubmitReady
    }[stage] ?? (start + end) / 2

    return Math.min(0.98, Math.max(0, target / dur))
  }

  #seekToStage(stage) {
    if (!this.#trigger || this.#reducedMotion()) {
      this.#setSeeking(false)
      return
    }

    const progress = this.#progressForStage(stage)
    const top = this.#trigger.start + (this.#trigger.end - this.#trigger.start) * progress
    this.#setSeeking(true)

    clearTimeout(this.#seekTimer)
    if (this.#seekRaf != null) cancelAnimationFrame(this.#seekRaf)
    const started = performance.now()
    const from = window.scrollY
    const distance = top - from
    let previousScrollY = window.scrollY
    let stableTicks = 0

    const scroll = (now) => {
      const elapsed = now - started
      const t = Math.min(1, elapsed / SEEK_SCROLL_MS)
      const eased = t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2
      window.scrollTo(0, from + distance * eased)

      if (t < 1) {
        this.#seekRaf = requestAnimationFrame(scroll)
      } else {
        this.#seekRaf = null
        window.scrollTo(0, top)
      }
    }

    this.#seekRaf = requestAnimationFrame(scroll)

    const settle = () => {
      const scrollY = window.scrollY
      stableTicks = Math.abs(scrollY - previousScrollY) <= 1 ? stableTicks + 1 : 0
      previousScrollY = scrollY

      const reachedTarget = Math.abs(scrollY - top) <= 2
      const current = this.#timeline?.progress() ?? progress
      const close = Math.abs(current - progress) <= SEEK_EPS
      const elapsed = performance.now() - started
      const timedOut = elapsed >= SEEK_MAX_MS
      const scrubSettled = (reachedTarget && close) || (stableTicks >= 4 && elapsed >= SEEK_SCROLL_MS)

      if (this.#seekRaf != null || (!scrubSettled && !timedOut)) {
        this.#seekTimer = setTimeout(settle, 32)
        return
      }

      this.#setSeeking(false)
      this.#syncFromTimeline()
      // Keep the selected beat only when its scroll target was reached.
      if (reachedTarget && this.activeValue !== stage) {
        this.#commitStage(stage, this.#publishedFor(stage) ?? false)
      }
    }

    this.#seekTimer = setTimeout(settle, 32)
  }

  #setSeeking(on) {
    this.#seeking = on
    this.element.classList.toggle("is-seeking", on)
    if (this.hasLandingDemoOutlet) {
      this.landingDemoOutlet.setSeeking(on)
      if (on) this.#setSiteCrossing(false)
    }
  }

  #syncDemo(stage, published) {
    if (!this.hasLandingDemoOutlet) return
    this.landingDemoOutlet.setStage({ params: { stage, published } })
  }

  #apply() {
    const mobile = this.#mobilePin()

    this.stepTargets.forEach((el) => {
      const on = el.dataset.landingStepsStageParam === this.activeValue
      const item = el.closest(".landing-step-item")
      el.classList.toggle("is-active", on)
      item?.classList.toggle("is-active", on)
      if (on) {
        el.setAttribute("aria-current", "step")
      } else {
        el.removeAttribute("aria-current")
      }
      if (item) {
        if (mobile && !this.#reducedMotion()) {
          item.setAttribute("aria-hidden", on ? "false" : "true")
          if (on) item.removeAttribute("inert")
          else item.setAttribute("inert", "")
        } else {
          item.removeAttribute("aria-hidden")
          item.removeAttribute("inert")
        }
      }
    })

    this.#slideSteps(this.#seeking)
  }

  #stepItems(list) {
    return [ ...list.querySelectorAll(":scope > .landing-step-item") ]
  }

  #slideSteps(instant = false) {
    if (!this.hasListTarget) return
    const list = this.listTarget
    const items = this.#stepItems(list)

    if (!this.#mobilePin() || this.#reducedMotion()) {
      this.#clearStepSlide()
      return
    }

    const index = Math.max(0, this.#stages().indexOf(this.activeValue))
    const prev = this.#slideIndex

    // Park inactive slides stacked (xPercent 0, hidden) so scrollWidth stays ~1× viewport.
    // Only the previous/next pair translate during a transition.
    if (instant || prev === index) {
      items.forEach((item, i) => {
        gsap.set(item, { xPercent: 0, autoAlpha: i === index ? 1 : 0 })
      })
      this.#slideIndex = index
      return
    }

    const dir = index > prev ? 1 : -1

    items.forEach((item, i) => {
      if (i === index) {
        gsap.fromTo(
          item,
          { xPercent: dir * 100, autoAlpha: 1 },
          { xPercent: 0, autoAlpha: 1, duration: 0.4, ease: "power2.inOut", overwrite: "auto" }
        )
      } else if (i === prev) {
        gsap.to(item, {
          xPercent: -dir * 100,
          autoAlpha: 1,
          duration: 0.4,
          ease: "power2.inOut",
          overwrite: "auto",
          onComplete: () => gsap.set(item, { xPercent: 0, autoAlpha: 0 })
        })
      } else {
        gsap.set(item, { xPercent: 0, autoAlpha: 0 })
      }
    })

    this.#slideIndex = index
  }

  #clearStepSlide() {
    if (!this.hasListTarget) return
    const list = this.listTarget
    const items = this.#stepItems(list)
    gsap.killTweensOf([ list, ...items ])
    gsap.set([ list, ...items ], { clearProps: "transform,xPercent,opacity,visibility" })
    this.#slideIndex = Math.max(0, this.#stages().indexOf(this.activeValue))
  }

  #stages() {
    return this.stagesValue?.length ? this.stagesValue : DEFAULT_STAGES
  }

  // api → published; publish → draft; earlier beats leave published unset for setStage
  #publishedFor(stage) {
    if (stage === "api") return true
    if (stage === "publish") return false
    return undefined
  }

  #mobilePin() {
    return this.#mqNarrow?.matches ?? window.matchMedia("(max-width: 1023px)").matches
  }

  #runwayVh() {
    return this.#mobilePin() ? RUNWAY_VH_MOBILE : RUNWAY_VH_DESKTOP
  }

  #pinOffsetPx() {
    const header = document.querySelector("header")
    const gap = this.#mobilePin() ? PIN_GAP_MOBILE_PX : PIN_GAP_DESKTOP_PX
    return (header?.offsetHeight || 56) + gap
  }

  #pinStartOffsetPx() {
    const pinTop = this.#pinOffsetPx()
    const headerHeight = document.querySelector("header")?.offsetHeight || 56
    const demo = this.stageTarget.querySelector(".landing-stage-demo")
    const stageRect = this.stageTarget.getBoundingClientRect()
    const demoRect = demo?.getBoundingClientRect()
    const demoCenterInStage = demoRect
      ? demoRect.top - stageRect.top + demoRect.height / 2
      : stageRect.height / 2
    const viewportCenter = (headerHeight + window.innerHeight) / 2
    const centeredTop = viewportCenter - demoCenterInStage
    const clearance = this.#mobilePin()
      ? this.stageTarget.querySelector(".landing-steps-viewport")
      : demo
    const clearanceTopInStage = clearance
      ? clearance.getBoundingClientRect().top - stageRect.top
      : demoCenterInStage

    if (this.#mobilePin()) {
      return Math.round(pinTop - clearanceTopInStage + MOBILE_STEP_NAV_GAP_PX - PIN_GAP_MOBILE_PX)
    }

    return Math.round(Math.max(pinTop - clearanceTopInStage, centeredTop))
  }

  #syncPinTopVar() {
    document.documentElement.style.setProperty("--landing-pin-top", `${this.#pinOffsetPx()}px`)
  }

  #reducedMotion() {
    return this.#mqMotion?.matches ?? window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  #bindMedia() {
    this.#mqNarrow = window.matchMedia("(max-width: 1023px)")
    this.#mqMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
    this.#mqDesktop = window.matchMedia("(min-width: 1024px)")
    this.#mqPointer = window.matchMedia("(pointer: fine)")
    this.#mqHover = window.matchMedia("(hover: hover)")
    this.#onLayoutMq = () => this.#apply()
    this.#mqNarrow.addEventListener?.("change", this.#onLayoutMq)
    this.#mqMotion.addEventListener?.("change", this.#onLayoutMq)
  }

  #unbindMedia() {
    if (this.#onLayoutMq) {
      this.#mqNarrow?.removeEventListener?.("change", this.#onLayoutMq)
      this.#mqMotion?.removeEventListener?.("change", this.#onLayoutMq)
    }
    this.#onLayoutMq = null
    this.#mqNarrow = null
    this.#mqMotion = null
    this.#mqDesktop = null
    this.#mqPointer = null
    this.#mqHover = null
  }
}
