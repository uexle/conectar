import { Controller } from "@hotwired/stimulus"

// Masks a visible number input in the locale's format and keeps a hidden input with the canonical
// value ("1240.5"). Separators, unit, precision and the message arrive as values from the server.
export default class extends Controller {
  static targets = ["visible", "hidden"]
  static values = {
    decimal: { type: String, default: "." },
    delimiter: { type: String, default: "," },
    format: { type: String, default: "decimal" },
    precision: Number,
    unit: String,
    unitFormat: String,
    invalid: String
  }

  input() {
    const field = this.visibleTarget
    const raw = field.value
    const text = this.#sanitize(raw)
    if (text !== raw) {
      const caret = Math.max(0, (field.selectionStart ?? raw.length) - (raw.length - text.length))
      field.value = text
      field.setSelectionRange(caret, caret)
    }

    const canonical = this.#canonical(text.split(this.decimalValue))
    this.#set(canonical, Number.isNaN(Number(canonical)))
  }

  // Back to the editable text (no unit, no delimiters) when the person enters the field.
  focus() {
    if (!this.hiddenTarget.value) return
    this.visibleTarget.value = this.hiddenTarget.value.replace(".", this.decimalValue)
  }

  blur() {
    const canonical = this.hiddenTarget.value
    if (!canonical) return

    const [whole, fraction = ""] = this.#rounded(canonical).split(".")
    this.hiddenTarget.value = fraction ? `${whole}.${fraction}` : whole
    this.visibleTarget.value = this.#display(whole, fraction)
  }

  // Only what can still become a number: digits, one minus up front, one decimal separator, and
  // thousands separators before it. Anything else is dropped as it is typed or pasted.
  #sanitize(raw) {
    let decimalSeen = false
    return Array.from(raw).filter((char, index) => {
      if (char === "-") return index === 0
      if (char === this.decimalValue) return !decimalSeen && (decimalSeen = true)
      if (char === this.delimiterValue) return !decimalSeen
      return char >= "0" && char <= "9"
    }).join("")
  }

  #canonical(parts) {
    const sign = parts[0].startsWith("-") ? "-" : ""
    const whole = parts[0].replaceAll(this.delimiterValue, "").replace("-", "")
    const fraction = parts[1] || ""
    if (!whole && !fraction) return ""
    return `${sign}${whole || "0"}${fraction ? `.${fraction}` : ""}`
  }

  #rounded(canonical) {
    if (!this.hasPrecisionValue) return canonical
    const fraction = canonical.split(".")[1] || ""
    return fraction.length > this.precisionValue ? Number(canonical).toFixed(this.precisionValue) : canonical
  }

  #display(whole, fraction) {
    const digits = this.hasPrecisionValue ? fraction.padEnd(this.precisionValue, "0") : fraction
    const sign = whole.startsWith("-") ? "-" : ""
    const grouped = whole.replace("-", "").replace(/\B(?=(\d{3})+(?!\d))/g, this.delimiterValue)
    const number = `${sign}${grouped}${digits ? this.decimalValue + digits : ""}`
    if (this.formatValue !== "currency") return number
    return this.unitFormatValue.replace("%u", this.unitValue).replace("%n", number)
  }

  #set(canonical, invalid) {
    this.hiddenTarget.value = canonical
    this.visibleTarget.setCustomValidity(invalid ? this.invalidValue : "")
    this.#mark(invalid)
  }

  // Danger outline for a value this controller rejected; a server-side aria-invalid is left alone.
  #mark(invalid) {
    if (invalid) {
      this.markedInvalid = true
      this.visibleTarget.setAttribute("aria-invalid", "true")
    } else if (this.markedInvalid) {
      this.markedInvalid = false
      this.visibleTarget.removeAttribute("aria-invalid")
    }
  }
}
