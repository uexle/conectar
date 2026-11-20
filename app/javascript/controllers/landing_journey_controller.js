import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["tab", "panel", "scene"]

  connect() {
    this.desktop = matchMedia("(min-width: 64rem)")
    this.observer = new IntersectionObserver((entries) => {
      for (const { target, isIntersecting } of entries) {
        if (!isIntersecting) continue
        target.dataset.play = ""
        this.observer.unobserve(target)
      }
    }, { threshold: 0.2 })
    this.breakpoint = () => this.refresh()
    this.desktop.addEventListener("change", this.breakpoint)
    this.refresh()
  }

  disconnect() {
    this.observer.disconnect()
    this.desktop.removeEventListener("change", this.breakpoint)
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  refresh() {
    this.element.dataset.journeyReady = ""
    const windows = this.element.querySelectorAll("[data-landing-journey-window]")
    this.sceneTargets.forEach((scene, index) => {
      if (this.desktop.matches) {
        const copy = scene.cloneNode(true)
        copy.removeAttribute("data-landing-journey-target")
        windows[index].replaceChildren(copy)
        this.observer.unobserve(scene)
      } else {
        windows[index].replaceChildren()
        if (!scene.hasAttribute("data-play")) this.observer.observe(scene)
      }
    })
    this.#activate(this.index ?? 0)
    this.schedule()
  }

  keepPlayed(event) {
    if (event.detail.attributeName === "data-play" && this.sceneTargets.includes(event.target)) {
      event.preventDefault()
    }
  }

  select(event) {
    this.#activate(this.tabTargets.indexOf(event.currentTarget))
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
    this.#activate(next)
    tabs[next].focus({ preventScroll: true })
  }

  schedule() {
    if (!this.desktop?.matches || this.frame) return

    this.frame = requestAnimationFrame(() => {
      this.frame = null
      const tabs = this.tabTargets
      const first = tabs[0]?.getBoundingClientRect()
      const last = tabs.at(-1)?.getBoundingClientRect()
      if (!first || first.top >= innerHeight || last.bottom <= 80) return

      const guide = Math.max(108, innerHeight * 0.27)
      const reached = tabs.findLastIndex((tab) => tab.getBoundingClientRect().top <= guide)
      this.#activate(Math.max(0, reached))
    })
  }

  #activate(index) {
    this.index = index
    const panels = this.panelTargets
    this.tabTargets.forEach((tab, position) => {
      const selected = index === position
      tab.setAttribute("aria-selected", selected)
      tab.tabIndex = selected ? 0 : -1
      const panel = panels[position]
      panel.setAttribute("aria-hidden", !selected)
      panel.inert = !selected
      panel.querySelector("[data-landing-scene]")?.toggleAttribute("data-play", selected)
    })
  }
}
