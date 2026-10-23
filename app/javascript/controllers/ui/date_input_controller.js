import { Controller } from "@hotwired/stimulus"

// Masks a visible date input in the locale's format (`%d/%m/%Y`) and keeps a hidden input with
// the ISO date. The format and the message arrive as values from the server.
export default class extends Controller {
  static targets = ["visible", "hidden"]
  static values = { format: String, invalid: String }

  input() {
    const digits = this.visibleTarget.value.replace(/\D/g, "")
    const text = this.#mask(digits)
    if (text !== this.visibleTarget.value) this.visibleTarget.value = text

    if (!digits) return this.#set("", false)

    const iso = this.#iso(digits)
    this.#set(iso, !iso)
  }

  // The format tokens in order, with their widths: [["d", 2], ["m", 2], ["Y", 4]].
  get #tokens() {
    return Array.from(this.formatValue.matchAll(/%([dmY])/g), ([, token]) => [token, token === "Y" ? 4 : 2])
  }

  get #separator() {
    return this.formatValue.replace(/%[dmY]/g, "")[0]
  }

  #mask(digits) {
    const groups = []
    let rest = digits
    for (const [, width] of this.#tokens) {
      if (!rest) break
      groups.push(rest.slice(0, width))
      rest = rest.slice(width)
    }
    return groups.join(this.#separator)
  }

  #iso(digits) {
    const tokens = this.#tokens
    if (digits.length !== tokens.reduce((sum, [, width]) => sum + width, 0)) return ""

    const parts = {}
    let offset = 0
    for (const [token, width] of tokens) {
      parts[token] = Number(digits.slice(offset, offset + width))
      offset += width
    }

    const date = new Date(Date.UTC(parts.Y, parts.m - 1, parts.d))
    date.setUTCFullYear(parts.Y)
    const real = date.getUTCFullYear() === parts.Y && date.getUTCMonth() === parts.m - 1 && date.getUTCDate() === parts.d
    if (!real || parts.Y < 1) return ""

    return [String(parts.Y).padStart(4, "0"), String(parts.m).padStart(2, "0"), String(parts.d).padStart(2, "0")].join("-")
  }

  #set(iso, invalid) {
    this.hiddenTarget.value = iso
    this.visibleTarget.setCustomValidity(invalid ? this.invalidValue : "")
  }
}
