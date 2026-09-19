// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

Turbo.StreamActions.set_document_lang = function () {
  const lang = this.getAttribute("lang")
  if (lang) document.documentElement.lang = lang
}

Turbo.StreamActions.set_document_title = function () {
  const title = this.getAttribute("title")
  if (title) document.title = title
}
