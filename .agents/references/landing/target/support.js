// Runtime mínimo das pranchetas *.dc.html da landing e do guia (export do canvas no claude.ai), com lifecycle, ref e props cruas.
(() => {
  document.documentElement.appendChild(Object.assign(document.createElement("style"), { textContent: "x-dc{display:none}" }))
  class DCLogic {
    constructor(props) { this.props = props; this.state = {} }
    setState(patch) { Object.assign(this.state, patch); this.__draw() }
    forceUpdate() { this.__draw() }
  }
  const sources = {}
  function parse(text) {
    const body = text.match(/<x-dc>([\s\S]*)<\/x-dc>/)[1]
    const helmet = (body.match(/<helmet>([\s\S]*?)<\/helmet>/) || [, ""])[1]
    const markup = body.replace(/<helmet>[\s\S]*?<\/helmet>/, "")
      .replace(/<sc-(for|if)\b/g, "<template data-sc=\"$1\"").replace(/<\/sc-(for|if)>/g, "</template>")
    const script = text.match(/<script type="text\/x-dc"[^>]*data-props='([^']*)'[^>]*>([\s\S]*?)<\/script>/)
    const template = document.createElement("template")
    template.innerHTML = markup
    const Component = new Function("DCLogic", `${script[2]}; return Component`)(DCLogic)
    const defaults = {}
    Object.entries(JSON.parse(script[1])).forEach(([key, spec]) => { if (!key.startsWith("$") && "default" in spec) defaults[key] = spec.default })
    return { helmet, template, Component, defaults }
  }
  async function load(name) {
    if (sources[name]) return sources[name]
    const response = await fetch(`${name}.dc.html`)
    const source = parse(await response.text())
    sources[name] = source
    document.head.insertAdjacentHTML("beforeend", source.helmet)
    const imports = [...source.template.innerHTML.matchAll(/<dc-import name="(\w+)"/g)].map((m) => m[1])
    await Promise.all(imports.map(load))
    return source
  }
  function resolve(path, scope) {
    if (path === "true") return true
    if (path === "false") return false
    if (/^-?\d+(\.\d+)?$/.test(path)) return Number(path)
    return path.split(".").reduce((v, k) => (v == null ? undefined : v[k]), scope)
  }
  const interpolate = (text, scope) => text.replace(/\{\{([^}]+)\}\}/g, (_, path) => {
    const value = resolve(path.trim(), scope)
    if (value === undefined && !/^\$/.test(path.trim())) console.warn("HOLE VAZIO", path)
    return value == null ? "" : String(value)
  })
  function setAttribute(element, name, raw, scope) {
    const whole = raw.match(/^\{\{([^}]+)\}\}$/)
    if (!whole) return element.setAttribute(name, interpolate(raw, scope))
    const value = resolve(whole[1].trim(), scope)
    if (value === undefined) console.warn("ATTR VAZIO", name, raw)
    if (name === "ref" && typeof value === "function") return value(element)
    if (typeof value === "function" && /^on[a-z]/i.test(name)) return element.addEventListener(name.slice(2).toLowerCase(), value)
    if (value === true) return element.setAttribute(name, "")
    if (value === false || value == null) return
    element.setAttribute(name, String(value))
    if (name === "value") element.__v = String(value)
  }
  function draw(node, scope, into, kids) {
    node.childNodes.forEach((child) => {
      if (child.nodeType === Node.TEXT_NODE) return into.appendChild(document.createTextNode(interpolate(child.textContent, scope)))
      if (child.nodeType !== Node.ELEMENT_NODE) return
      if (child.tagName === "TEMPLATE" && child.dataset.sc === "for") {
        const list = resolve(child.getAttribute("list").replace(/[{}]/g, "").trim(), scope) || []
        const as = child.getAttribute("as")
        return list.forEach((item, i) => draw(child.content, { ...scope, [as]: item, $index: i }, into, kids))
      }
      if (child.tagName === "TEMPLATE" && child.dataset.sc === "if") {
        if (resolve(child.getAttribute("value").replace(/[{}]/g, "").trim(), scope)) draw(child.content, scope, into, kids)
        return
      }
      if (child.tagName === "DC-IMPORT") {
        const props = {}
        for (const { name, value } of child.attributes) {
          if (name === "name" || name.startsWith("hint-")) continue
          const key = name.replace(/-([a-z])/g, (_, c) => c.toUpperCase())
          const whole = value.match(/^\{\{([^}]+)\}\}$/)
          props[key] = whole ? resolve(whole[1].trim(), scope) : interpolate(value, scope)
        }
        const host = document.createElement("div")
        into.appendChild(host)
        return kids.push(mount(sources[child.getAttribute("name")], props, host))
      }
      const element = document.importNode(child, false)
      for (const { name } of [...element.attributes]) element.removeAttribute(name)
      for (const { name, value } of child.attributes) {
        if (name.startsWith("hint-")) continue
        setAttribute(element, name, value, scope)
      }
      draw(child.tagName === "TEMPLATE" ? child.content : child, scope, element, kids)
      if (element.__v != null && element.tagName === "SELECT") element.value = element.__v
      into.appendChild(element)
    })
  }
  function unmount(c) { (c.__kids || []).forEach(unmount); if (c.componentWillUnmount) c.componentWillUnmount() }
  function mount(source, props, host) {
    const component = new source.Component({ ...source.defaults, ...props })
    const state = host.parentElement === document.body && new URLSearchParams(location.search).get("state")
    if (state) component.state = { ...component.state, ...JSON.parse(state) }
    component.__draw = () => {
      const sx = [...host.querySelectorAll("[data-keep-scroll]")].map((e) => e.scrollTop)
      ;(component.__kids || []).forEach(unmount)
      component.__kids = []
      const fragment = document.createDocumentFragment()
      draw(source.template.content, component.renderVals(), fragment, component.__kids)
      host.replaceChildren(fragment)
      ;[...host.querySelectorAll("[data-keep-scroll]")].forEach((e, i) => { if (sx[i]) e.scrollTop = sx[i] })
    }
    component.__draw()
    setTimeout(() => component.componentDidMount && component.componentDidMount(), 0)
    return component
  }
  window.addEventListener("DOMContentLoaded", async () => {
    const host = document.createElement("div")
    document.body.appendChild(host)
    const name = decodeURIComponent(location.pathname.split("/").pop()).replace(/\.dc\.html$/, "")
    const q = new URLSearchParams(location.search)
    const props = q.get("props") ? JSON.parse(q.get("props")) : {}
    mount(await load(name), props, host)
  })
})()
