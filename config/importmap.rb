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
