RailsIcons.configure do |config|
  config.default_library = "hugeicons"

  config.libraries.hugeicons.default.css = "size-5"
  config.libraries.hugeicons.default.stroke_width = "1.5"
  # data-slot is what recolors the hardcoded Hugeicons stroke (app/assets/tailwind/application.css).
  config.libraries.hugeicons.default.data = { slot: "icon" }
end
