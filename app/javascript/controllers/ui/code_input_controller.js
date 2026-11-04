import { Controller } from "@hotwired/stimulus"

// Six boxes over the one `code` field rendered by Ui::CodeInput. Without JS the field stays; here it
// is hidden and always holds the digits of the boxes, so the form sends the same parameter. The
// sixth digit submits the form once (again only after the code changes).
export default class extends Controller {
  static targets = ["label", "field", "group", "digit"]

  connect() {
    const focus = this.fieldTarget.autofocus || document.activeElement === this.fieldTarget
    this.submitted = false
    this.fieldTarget.hidden = true
    this.fieldTarget.required = false
    this.groupTarget.hidden = false
    this.labelTarget.htmlFor = this.digitTargets[0].id
    this.#fill(this.#digits(this.fieldTarget.value), 0)
    if (focus) this.digitTargets[0].focus()
  }

  // One digit moves on; more than one (autofill, a fast typist over a selection) spreads from here.
  input(event) {
    const box = event.target
    const digits = this.#digits(box.value)
    const index = this.digitTargets.indexOf(box)

    if (digits.length > 1) {
      this.#focus(this.#fill(digits, index))
    } else {
      box.value = digits
      if (digits) this.#focus(index + 1)
    }
    this.#sync()
  }

  // A pasted code fills the six boxes from the first, whatever box has the focus.
  paste(event) {
    event.preventDefault()
    const digits = this.#digits(event.clipboardData?.getData("text") ?? "")
    if (!digits) return

    this.digitTargets.forEach((box) => { box.value = "" })
    this.#focus(this.#fill(digits, 0))
    this.#sync()
  }

  keydown(event) {
    const index = this.digitTargets.indexOf(event.target)
    if (event.key === "Backspace" && event.target.value === "" && index > 0) {
      event.preventDefault()
      this.#focus(index - 1)
    } else if (event.key === "ArrowLeft") {
      event.preventDefault()
      this.#focus(index - 1)
    } else if (event.key === "ArrowRight") {
      event.preventDefault()
      this.#focus(index + 1)
    }
  }

  select(event) {
    event.target.select()
  }

  #digits(text) {
    return text.replace(/\D/g, "").slice(0, this.digitTargets.length)
  }

  // Writes the digits from box `start` on and returns the box to focus next.
  #fill(digits, start) {
    const boxes = this.digitTargets
    Array.from(digits).slice(0, boxes.length - start).forEach((digit, offset) => { boxes[start + offset].value = digit })
    return Math.min(start + digits.length, boxes.length - 1)
  }

  #focus(index) {
    const box = this.digitTargets[index]
    if (box) box.focus()
  }

  #sync() {
    const code = this.digitTargets.map((box) => box.value).join("")
    this.fieldTarget.value = code
    if (code.length < this.digitTargets.length) {
      this.submitted = false
    } else if (!this.submitted) {
      this.submitted = true
      const form = this.element.closest("form")
      form?.requestSubmit(form.querySelector("button[type=submit], input[type=submit]") ?? undefined)
    }
  }
}
