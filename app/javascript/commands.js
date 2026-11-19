// The actions of the page (ChromeHelper#command_attributes): the `[data-command]` elements the person sees
// and may press now. The palette lists them when it opens; the keyboard controller presses the one that
// declares a key. Both click the element the view rendered, so they inherit its authorization.
export function pageCommands() {
  return [ ...document.querySelectorAll("[data-command]") ].filter((element) =>
    !element.disabled && element.getAttribute("aria-disabled") !== "true" &&
    !element.closest("[hidden], [inert], dialog:not([open])") &&
    (!element.checkVisibility || element.checkVisibility()))
}
