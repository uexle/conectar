import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["tab", "panel", "scene", "track", "stage", "browser"]

  connect() {
    this.desktop = matchMedia("(min-width: 64rem) and (min-height: 40rem)")
    this.motion = matchMedia("(prefers-reduced-motion: reduce)")
    this.observer = new IntersectionObserver((entries) => {
      for (const { target, intersectionRatio } of entries) {
        const visible = intersectionRatio >= 0.2
        if (target === this.stageTarget) {
          const entered = visible && !this.stageVisible
          this.stageVisible = visible
          if (entered) this.#play(this.panelTargets[this.index])
          continue
        }
        if (!visible) continue
        target.dataset.play = ""
        this.observer.unobserve(target)
      }
    }, { threshold: 0.2 })
    this.breakpoint = () => this.refresh()
    this.desktop.addEventListener("change", this.breakpoint)
    this.motion.addEventListener("change", this.breakpoint)
    this.resize = new ResizeObserver(() => this.measure())
    this.resize.observe(this.stageTarget)
    this.observer.observe(this.stageTarget)
    this.refresh()
  }

  disconnect() {
    this.observer.disconnect()
    this.resize.disconnect()
    this.desktop.removeEventListener("change", this.breakpoint)
    this.motion.removeEventListener("change", this.breakpoint)
    this.modeAnimation?.cancel()
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  refresh() {
    this.element.dataset.journeyReady = ""
    const windows = this.element.querySelectorAll("[data-landing-journey-window]")
    this.browserTarget.replaceChildren()
    if (this.desktop.matches) {
      this.browserTarget.append(this.sceneTargets[0].querySelector("[data-landing-browser-bar]").cloneNode(true))
    }
    this.sceneTargets.forEach((scene, index) => {
      if (this.desktop.matches) {
        const copy = scene.cloneNode(false)
        copy.removeAttribute("data-landing-journey-target")
        copy.removeAttribute("data-play")
        const content = scene.querySelector("[data-landing-browser-content], [data-landing-terminal]")
        copy.append(content.cloneNode(true))
        windows[index].replaceChildren(copy)
        this.observer.unobserve(scene)
      } else {
        windows[index].replaceChildren()
        if (!scene.hasAttribute("data-play")) this.observer.observe(scene)
      }
    })
    this.#activate(this.index ?? 0)
    this.measure()
  }

  measure() {
    if (!this.desktop.matches) return

    this.trackTarget.style.setProperty("--landing-stage-height", this.stageTarget.offsetHeight + "px")
    this.schedule()
  }

  keepPlayed(event) {
    if (event.detail.attributeName === "data-play" && this.sceneTargets.includes(event.target)) {
      event.preventDefault()
    }
  }

  select(event) {
    this.#goTo(this.tabTargets.indexOf(event.currentTarget))
  }

  keys(event) {
    const tabs = this.tabTargets
    const index = tabs.indexOf(event.target)
    if (index < 0) return
    let next
    switch (event.key) {
      case "ArrowDown": next = (index + 1) % tabs.length; break
      case "ArrowUp": next = (index - 1 + tabs.length) % tabs.length; break
      case "Home": next = 0; break
      case "End": next = tabs.length - 1; break
      default: return
    }
    event.preventDefault()
    this.#goTo(next)
    tabs[next].focus({ preventScroll: true })
  }

  schedule() {
    if (!this.desktop?.matches || this.motion.matches || this.frame) return

    this.frame = requestAnimationFrame(() => {
      this.frame = null
      const track = this.trackTarget.getBoundingClientRect()
      if (track.top >= innerHeight || track.bottom <= 0) return

      const pinTop = parseFloat(getComputedStyle(this.stageTarget).top)
      const distance = track.height - this.stageTarget.offsetHeight
      if (distance <= 0) return

      const last = this.tabTargets.length - 1
      // Give the first and last panels a full step inside the sticky range too.
      const step = Math.floor((pinTop - track.top) * (last + 1) / distance)
      const index = Math.min(last, Math.max(0, step))
      if (index !== this.index) this.#activate(index)
    })
  }

  #goTo(index) {
    if (!this.motion.matches) {
      const track = this.trackTarget.getBoundingClientRect()
      const pinTop = parseFloat(getComputedStyle(this.stageTarget).top)
      const distance = track.height - this.stageTarget.offsetHeight
      // Jump to the middle of the chapter's scroll interval so scrolling can continue either way.
      scrollTo({ top: scrollY + track.top - pinTop + (index + 0.5) * distance / this.tabTargets.length, behavior: "instant" })
    }
    this.#activate(index)
  }

  #activate(index) {
    const previous = this.sceneTargets[this.index]?.dataset.landingScene
    const current = this.sceneTargets[index].dataset.landingScene
    const changed = this.index !== index
    this.index = index
    const terminal = current === "connect"
    if (!terminal) this.browserIndex = index
    const browserIndex = this.browserIndex ?? index - 1
    const address = this.browserTarget.querySelector("[data-landing-browser-address]")
    const destination = this.sceneTargets[browserIndex].querySelector("[data-landing-browser-address]")
    if (address && destination) address.textContent = destination.textContent
    const panels = this.panelTargets
    this.tabTargets.forEach((tab, position) => {
      const selected = index === position
      tab.setAttribute("aria-selected", selected)
      tab.tabIndex = selected ? 0 : -1
      const panel = panels[position]
      panel.setAttribute("aria-hidden", !selected)
      panel.toggleAttribute("data-browser-underlay", terminal && position === browserIndex)
      panel.inert = !selected
    })
    if (changed || !panels[index].querySelector("[data-play]")) this.#play(panels[index])
    if (changed) this.#moveMode(panels[index], previous, current)
  }

  #moveMode(panel, previous, current) {
    this.modeAnimation?.cancel()
    if (!this.stageVisible || this.motion.matches) return
    const forward = previous === "publish" && current === "fill"
    const reverse = previous === "fill" && current === "publish"
    if (!forward && !reverse) return

    const from = panel.querySelector(`[data-landing-mode=${forward ? "structure" : "data"}]`)
    const to = panel.querySelector(`[data-landing-mode=${forward ? "data" : "structure"}]`)
    const indicator = panel.querySelector("[data-landing-mode-indicator]")
    if (!to?.offsetWidth || !from?.offsetWidth) return

    this.modeAnimation = indicator.animate(
      [{ transform: `translateX(${from.offsetLeft - to.offsetLeft}px) scaleX(${from.offsetWidth / to.offsetWidth})` },
       { transform: "none" }],
      { duration: 300, easing: getComputedStyle(indicator).getPropertyValue("--ui-ease").trim() }
    )
  }

  #play(panel) {
    if (!this.stageVisible || this.motion.matches) return

    const scene = panel?.querySelector("[data-landing-scene]")
    if (!scene) return
    if (scene.hasAttribute("data-play")) {
      scene.removeAttribute("data-play")
      // Apply the reset before restarting a chapter already visited.
      scene.getBoundingClientRect()
    }
    scene.dataset.play = ""
  }
}
