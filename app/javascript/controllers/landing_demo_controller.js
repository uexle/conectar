import { Controller } from "@hotwired/stimulus"

const STAGES = [ "account", "environment", "publish", "api" ]

// Product sample state machine — no GSAP. Stages from landing-steps scrub/click,
// or from chrome back/forward and in-demo nav.
export default class extends Controller {
  static targets = [
    "accountPanel",
    "environmentPanel",
    "modelPanel",
    "apiPanel",
    "modelTab",
    "apiTab",
    "tablist",
    "publishButton",
    "draftBadge",
    "liveBadge",
    "host",
    "live",
    "surface",
    "sidebar",
    "portalNav",
    "tenantNav",
    "navHome",
    "navOrganization",
    "navModels",
    "ghost",
    "ghostPulse",
    "backButton",
    "forwardButton"
  ]
  static outlets = [ "landing-steps" ]
  static values = {
    published: { type: Boolean, default: false },
    mode: { type: String, default: "model" },
    stage: { type: String, default: "account" }
  }

  #userDriving = false
  #idleTimer = null
  #seeking = false
  #lastRenderKey = ""

  connect() {
    this.#render()
  }

  disconnect() {
    clearTimeout(this.#idleTimer)
  }

  userInteract() {
    this.#userDriving = true
    this.element.classList.add("is-user-driving")
    clearTimeout(this.#idleTimer)
    this.#idleTimer = setTimeout(() => {
      this.#userDriving = false
      this.element.classList.remove("is-user-driving")
    }, 2400)
  }

  get userDriving() {
    return this.#userDriving
  }

  setSeeking(on) {
    this.#seeking = on
    this.element.classList.toggle("is-seeking", on)
  }

  beginSiteCross() {
    this.element.classList.add("is-site-crossing")
    if (this.hasHostTarget) this.hostTarget.classList.add("is-swapping")
  }

  endSiteCross() {
    this.element.classList.remove("is-site-crossing")
    if (this.hasHostTarget) this.hostTarget.classList.remove("is-swapping")
  }

  cursorPoint(name) {
    return this.element.querySelector(`[data-landing-cursor="${name}"]`)
  }

  publish() {
    if (this.stageValue === "account" || this.stageValue === "environment") return
    this.publishedValue = true
    this.modeValue = "model"
    this.stageValue = "publish"
  }

  showModel() {
    if (this.stageValue === "account" || this.stageValue === "environment") return
    this.modeValue = "model"
    if (this.stageValue === "api") this.stageValue = "publish"
  }

  showApi() {
    this.modeValue = "api"
    this.publishedValue = true
    this.stageValue = "api"
  }

  setStage({ params: { stage, published } }) {
    this.stageValue = stage
    if (stage === "account" || stage === "environment") {
      this.publishedValue = false
      this.modeValue = "model"
    } else if (stage === "publish") {
      this.modeValue = "model"
      if (typeof published === "boolean") {
        this.publishedValue = published
      }
    } else if (stage === "api") {
      this.publishedValue = true
      this.modeValue = "api"
    }
  }

  goHome(event) {
    event?.preventDefault?.()
    this.#requestStage("account")
  }

  goOrganization(event) {
    event?.preventDefault?.()
    this.#requestStage("environment")
  }

  goCreateEnvironment(event) {
    event?.preventDefault?.()
    this.#requestStage("publish")
  }

  back(event) {
    event?.preventDefault?.()
    const index = STAGES.indexOf(this.stageValue)
    if (index <= 0) return
    this.#requestStage(STAGES[index - 1])
  }

  forward(event) {
    event?.preventDefault?.()
    const index = STAGES.indexOf(this.stageValue)
    if (index < 0 || index >= STAGES.length - 1) return
    this.#requestStage(STAGES[index + 1])
  }

  publishedValueChanged() { this.#render() }
  modeValueChanged() { this.#render() }
  stageValueChanged() { this.#render() }

  #requestStage(stage) {
    if (!STAGES.includes(stage) || stage === this.stageValue) return

    if (this.hasLandingStepsOutlet) {
      this.landingStepsOutlet.goToStage(stage)
      return
    }

    this.setStage({ params: { stage } })
  }

  #render() {
    const stage = this.stageValue
    const published = this.publishedValue
    const api = this.modeValue === "api" || stage === "api"
    const portal = stage === "account" || stage === "environment"
    const key = `${stage}:${published}:${api}`
    if (key === this.#lastRenderKey && !this.#seeking) return
    this.#lastRenderKey = key

    this.#setPanel(this.accountPanelTargets, stage === "account")
    this.#setPanel(this.environmentPanelTargets, stage === "environment")
    this.#setPanel(this.modelPanelTargets, stage === "publish" && !api)
    this.#setPanel(this.apiPanelTargets, api)

    this.surfaceTargets.forEach((el) => {
      el.classList.toggle("is-publish-focus", stage === "publish" && !published && !api)
    })

    this.tablistTargets.forEach((el) => { el.hidden = true })

    // Sidebar: sm+ for in-app beats; hidden on API (external) and below sm
    this.sidebarTargets.forEach((el) => {
      el.hidden = false
      el.classList.add("hidden")
      if (api) {
        el.classList.remove("sm:flex")
        el.classList.add("sm:hidden")
      } else {
        el.classList.remove("sm:hidden")
        el.classList.add("sm:flex")
      }
    })

    this.portalNavTargets.forEach((el) => { el.hidden = !portal || api })
    this.tenantNavTargets.forEach((el) => { el.hidden = portal || api })

    this.#setNavActive(this.navHomeTargets, stage === "account")
    this.#setNavActive(this.navOrganizationTargets, stage === "environment")
    this.#setNavActive(this.navModelsTargets, stage === "publish")

    this.draftBadgeTargets.forEach((el) => { el.hidden = published || portal || api })
    this.liveBadgeTargets.forEach((el) => { el.hidden = !published || portal || api })

    this.publishButtonTargets.forEach((el) => {
      el.disabled = published || portal || api
      el.classList.toggle("landing-demo-publish-pulse", stage === "publish" && !published)
    })

    if (this.hasHostTarget) {
      const map = {
        account: this.hostTarget.dataset.accountHost,
        environment: this.hostTarget.dataset.environmentHost,
        publish: published ? this.hostTarget.dataset.publishedHost : this.hostTarget.dataset.draftHost,
        api: this.hostTarget.dataset.liveHost
      }
      this.hostTarget.textContent = map[stage] || map.publish
    }

    this.liveTargets.forEach((el) => {
      el.textContent = this.#liveMessage(el, stage, published, api)
    })

    this.#syncHistoryButtons()
  }

  #syncHistoryButtons() {
    const index = STAGES.indexOf(this.stageValue)
    this.backButtonTargets.forEach((el) => {
      el.disabled = index <= 0
    })
    this.forwardButtonTargets.forEach((el) => {
      el.disabled = index < 0 || index >= STAGES.length - 1
    })
  }

  #setPanel(targets, active) {
    targets.forEach((el) => {
      el.classList.toggle("is-active", active)
      el.hidden = false
      el.toggleAttribute("inert", !active)
      el.setAttribute("aria-hidden", (!active).toString())
    })
  }

  #setNavActive(targets, active) {
    targets.forEach((el) => {
      el.classList.toggle("bg-neutral-content/12", active)
      if (active) {
        el.setAttribute("aria-current", "page")
      } else {
        el.removeAttribute("aria-current")
      }
    })
  }

  /** Cursor point relative to #landing-demo (panels stay laid out in the surface grid). */
  cursorOffset(name) {
    const point = this.cursorPoint(name)
    if (!point) return null

    const demoRect = this.element.getBoundingClientRect()
    const pointRect = point.getBoundingClientRect()
    return {
      x: pointRect.left + pointRect.width * 0.55 - demoRect.left,
      y: pointRect.top + pointRect.height * 0.55 - demoRect.top
    }
  }

  #liveMessage(el, stage, published, api) {
    if (stage === "account") return el.dataset.account || ""
    if (stage === "environment") return el.dataset.environment || ""
    if (api) return el.dataset.api || ""
    if (published) return el.dataset.published || ""
    return el.dataset.publish || ""
  }
}
