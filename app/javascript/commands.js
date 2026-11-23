// The actions of the page (ChromeHelper#command_attributes): the `[data-command]` elements the person sees
// and may press now. The palette lists them when it opens; the keyboard controller presses the one that
// declares a key. Both click the element the view rendered, so they inherit its authorization.
// An action with no control on screen (ChromeHelper#hidden_command, `data-command-hidden`) is a hidden
// element that nothing can focus: it counts while the place it sits in is in view.
export function pageCommands() {
  return [ ...document.querySelectorAll("[data-command]") ].filter((element) => {
    if (element.disabled || element.getAttribute("aria-disabled") === "true") return false

    const shown = element.hasAttribute("data-command-hidden") ? element.parentElement : element
    return shown && !shown.closest("[hidden], [inert], dialog:not([open])") && (!shown.checkVisibility || shown.checkVisibility())
  })
}
