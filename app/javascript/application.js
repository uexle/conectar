// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

function assignHtmlAttribute(name, value) {
  if (value) {
    document.documentElement.setAttribute(name, value)
  } else {
    document.documentElement.removeAttribute(name)
  }
}

// Revert pin/scrub before Turbo caches the page (avoids snapshot with pin-spacer).
document.addEventListener("turbo:before-cache", () => {
  window.Stimulus?.controllers.forEach((controller) => {
    if (typeof controller.teardown === "function") controller.teardown()
  })
})

// Drive replaces <body> and merges <head>, leaving <html> in place. Copy the
// incoming document's attributes so the server remains the source of truth.
document.addEventListener("turbo:before-render", (event) => {
  const incoming = event.detail.newBody?.ownerDocument
  if (!incoming || incoming === document) return

  const html = incoming.documentElement
  assignHtmlAttribute("data-theme", html.getAttribute("data-theme"))
  assignHtmlAttribute("lang", html.getAttribute("lang"))
})

Turbo.StreamActions.set_document_lang = function () {
  const lang = this.getAttribute("lang")
  if (lang) document.documentElement.lang = lang
}

Turbo.StreamActions.set_document_theme = function () {
  assignHtmlAttribute("data-theme", this.getAttribute("theme"))
}

Turbo.StreamActions.set_document_title = function () {
  const title = this.getAttribute("title")
  if (title) document.title = title
}
