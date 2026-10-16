import { Controller } from "@hotwired/stimulus"

// Decorative terminal: cycles GET then POST curl scenes.
// Scenes live in hidden DOM targets; screen receives clones. RM → final snapshot.
export default class extends Controller {
  static targets = [ "scene", "screen", "caret" ]

  #observer = null
  #timers = []
  #running = false
  #sceneIndex = 0
  #visHandler = null
  #bootRaf = null

  connect() {
    if (this.#reducedMotion()) {
      this.#paintFinal()
      return
    }

    this.#observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) this.#start()
          else this.#pause()
        })
      },
      { threshold: 0.12, rootMargin: "0px 0px -8% 0px" }
    )
    this.#observer.observe(this.element)

    this.#visHandler = () => {
      if (document.hidden) this.#pause()
      else if (this.#inView()) this.#start()
    }
    document.addEventListener("visibilitychange", this.#visHandler)

    this.#bootRaf = requestAnimationFrame(() => {
      this.#bootRaf = null
      if (this.#inView()) this.#start()
    })
  }

  disconnect() {
    this.teardown()
  }

  // Public for turbo:before-cache (application.js)
  teardown() {
    if (this.#bootRaf != null) {
      cancelAnimationFrame(this.#bootRaf)
      this.#bootRaf = null
    }
    this.#observer?.disconnect()
    this.#observer = null
    if (this.#visHandler) {
      document.removeEventListener("visibilitychange", this.#visHandler)
      this.#visHandler = null
    }
    this.#clearTimers()
    this.#running = false
  }

  #start() {
    if (this.#running || this.#reducedMotion()) return
    this.#running = true
    this.element.classList.add("is-playing")
    this.#clearTimers()
    this.#playScene(this.#sceneIndex)
  }

  #pause() {
    this.#running = false
    this.element.classList.remove("is-playing")
    this.#clearTimers()
  }

  #playScene(index) {
    if (!this.#running || !this.hasScreenTarget) return
    const scene = this.sceneTargets[index]
    if (!scene) return

    this.#sceneIndex = index
    this.element.dataset.scene = scene.dataset.sceneId || String(index)
    this.#mountScene(scene)

    const lines = [ ...this.screenTarget.querySelectorAll("[data-play-line]") ]
    let i = 0

    const next = () => {
      if (!this.#running) return
      if (i >= lines.length) {
        this.#after(this.#holdMs(scene), () => {
          if (!this.#running) return
          this.#softClear(() => {
            if (!this.#running) return
            const nextIndex = (index + 1) % this.sceneTargets.length
            this.#playScene(nextIndex)
          })
        })
        return
      }

      const line = lines[i]
      i += 1
      const kind = line.dataset.kind || "output"

      if (kind === "command") {
        this.#typeLine(line, () => this.#after(380, next))
      } else if (kind === "blank") {
        line.classList.add("is-on")
        this.#after(160, next)
      } else {
        line.classList.add("is-on")
        this.#after(Number(line.dataset.delay || 480), next)
      }
    }

    this.#after(320, next)
  }

  #mountScene(scene) {
    this.screenTarget.replaceChildren()
    this.screenTarget.classList.remove("is-clearing")

    scene.querySelectorAll("[data-line]").forEach((source) => {
      const kind = source.dataset.kind || "output"
      const tone = source.dataset.tone || kind

      if (kind === "blank") {
        const blank = document.createElement("div")
        blank.className = "landing-docs-term-line landing-docs-term-blank"
        blank.dataset.playLine = ""
        blank.dataset.kind = "blank"
        this.screenTarget.appendChild(blank)
        return
      }

      if (kind === "command") {
        const row = document.createElement("div")
        row.className = "landing-docs-term-row"
        const prompt = document.createElement("span")
        prompt.className = "landing-docs-term-prompt"
        prompt.setAttribute("aria-hidden", "true")
        prompt.textContent = "$"
        const line = document.createElement("span")
        line.className = "landing-docs-term-line landing-docs-term-line--command"
        line.dataset.playLine = ""
        line.dataset.kind = "command"
        line.dataset.text = this.#decodeText(source.textContent.trim())
        line.dataset.tone = tone
        row.append(prompt, line)
        this.screenTarget.appendChild(row)
        return
      }

      const line = document.createElement("div")
      line.className = `landing-docs-term-line landing-docs-term-line--${tone}`
      line.dataset.playLine = ""
      line.dataset.kind = kind
      line.dataset.delay = source.dataset.delay || "480"
      line.dataset.tone = tone
      line.textContent = this.#decodeText(source.textContent.trim())
      this.screenTarget.appendChild(line)
    })
  }

  #typeLine(line, done) {
    const full = line.dataset.text || ""
    line.textContent = ""
    line.classList.add("is-on", "is-typing")
    this.#showCaret(line)

    let i = 0
    const step = () => {
      if (!this.#running) return
      if (i >= full.length) {
        line.classList.remove("is-typing")
        this.#hideCaret()
        done()
        return
      }
      line.textContent = full.slice(0, i + 1)
      this.#showCaret(line)
      i += 1
      const ch = full[i - 1]
      const pause = ch === "\n" ? 70 : ch === " " ? 28 : 15
      this.#after(pause, step)
    }
    step()
  }

  #softClear(done) {
    if (!this.hasScreenTarget) {
      done()
      return
    }
    this.screenTarget.classList.add("is-clearing")
    this.#after(280, () => {
      // Caret is moved into typed lines; park it beside screen before wipe
      // so replaceChildren does not destroy the Stimulus target node.
      this.#parkCaret()
      this.screenTarget.replaceChildren()
      this.screenTarget.classList.remove("is-clearing")
      this.#after(180, done)
    })
  }

  #holdMs(scene) {
    return Number(scene.dataset.hold || 2400)
  }

  #decodeText(value) {
    return String(value || "").replace(/\\n/g, "\n")
  }

  #showCaret(line) {
    if (!this.hasCaretTarget) return
    line.appendChild(this.caretTarget)
    this.caretTarget.classList.add("is-on")
  }

  #hideCaret() {
    if (!this.hasCaretTarget) return
    this.caretTarget.classList.remove("is-on")
  }

  #parkCaret() {
    if (!this.hasCaretTarget || !this.hasScreenTarget) return
    this.caretTarget.classList.remove("is-on")
    this.screenTarget.insertAdjacentElement("afterend", this.caretTarget)
  }

  #paintFinal() {
    this.element.classList.add("is-final")
    const scene = this.sceneTargets[this.sceneTargets.length - 1] || this.sceneTargets[0]
    if (!scene || !this.hasScreenTarget) return
    this.#mountScene(scene)
    this.screenTarget.querySelectorAll("[data-play-line]").forEach((line) => {
      if (line.dataset.text) line.textContent = line.dataset.text
      line.classList.add("is-on")
    })
    this.#hideCaret()
  }

  #inView() {
    const r = this.element.getBoundingClientRect()
    const vh = window.innerHeight || document.documentElement.clientHeight
    return r.top < vh * 0.85 && r.bottom > vh * 0.15
  }

  #after(ms, fn) {
    const id = window.setTimeout(() => {
      this.#timers = this.#timers.filter((t) => t !== id)
      fn()
    }, ms)
    this.#timers.push(id)
  }

  #clearTimers() {
    this.#timers.forEach((id) => window.clearTimeout(id))
    this.#timers = []
  }

  #reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
