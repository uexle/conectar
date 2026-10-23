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
    const text = this.#sanitize(this.visibleTarget.value)
    if (text !== this.visibleTarget.value) this.visibleTarget.value = text

    const parts = text.split(this.decimalValue)
    if (parts.length > 2) return this.#set("", true)

    const canonical = this.#canonical(parts)
    this.#set(canonical, false)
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

  #sanitize(raw) {
    const allowed = new Set(["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", this.decimalValue, this.delimiterValue])
    return Array.from(raw).filter((char, index) => allowed.has(char) || (char === "-" && index === 0)).join("")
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
  }
}
