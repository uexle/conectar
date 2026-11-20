# Pin npm packages by running ./bin/importmap

pin "application"
pin "page_transitions"
pin "overlay_focus"
pin "sidebar_state"
pin "commands"
pin "toasts"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"

# GSAP 3.15 (landing pin/scrub only). ESM vendored — relative imports rewritten to bare pins for digested assets.
pin "gsap", to: "gsap.js" # @3.15.0
pin "gsap-core", to: "gsap-core.js" # @3.15.0
pin "CSSPlugin", to: "CSSPlugin.js" # @3.15.0
pin "Observer", to: "Observer.js" # @3.15.0
pin "gsap/ScrollTrigger", to: "ScrollTrigger.js" # @3.15.0
