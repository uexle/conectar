// Runtime mínimo das telas *.dc.html (formato exportado do protótipo no claude.ai).
// Suporta o que as telas usam: {{caminho}}, <sc-for>, <sc-if>, <dc-import>, props e setState.
// Abra por HTTP a partir da raiz do repo (ver ../README.md): o runtime lê o fonte de cada tela.
(() => {
  document.documentElement.appendChild(Object.assign(document.createElement("style"), { textContent: "x-dc{display:none}" }))

  class DCLogic {
    constructor(props) {
      this.props = props
      this.state = {}
    }

    setState(patch) {
      Object.assign(this.state, patch)
      this.__draw()
    }
  }

  const sources = {}

  // <sc-for>/<sc-if> viram <template>: dentro de <tbody> o parser HTML tiraria um elemento desconhecido do lugar.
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
    const imports = [...source.template.innerHTML.matchAll(/<dc-import name="(\w+)"/g)].map((match) => match[1])
    await Promise.all(imports.map(load))
    return source
  }

  function resolve(path, scope) {
    if (path === "true") return true
    if (path === "false") return false
    if (/^-?\d+(\.\d+)?$/.test(path)) return Number(path)
    return path.split(".").reduce((value, key) => (value == null ? undefined : value[key]), scope)
  }

  const interpolate = (text, scope) => text.replace(/\{\{([^}]+)\}\}/g, (_, path) => {
    const value = resolve(path.trim(), scope)
    return value == null ? "" : String(value)
  })

  function setAttribute(element, name, raw, scope) {
    const whole = raw.match(/^\{\{([^}]+)\}\}$/)
    if (!whole) return element.setAttribute(name, interpolate(raw, scope))
    const value = resolve(whole[1].trim(), scope)
    if (typeof value === "function" && /^on[A-Z]/.test(name)) return element.addEventListener(name.slice(2).toLowerCase(), value)
    if (value === true) return element.setAttribute(name, "")
    if (value === false || value == null) return
    element.setAttribute(name, String(value))
  }

  function draw(node, scope, into) {
    node.childNodes.forEach((child) => {
      if (child.nodeType === Node.TEXT_NODE) return into.appendChild(document.createTextNode(interpolate(child.textContent, scope)))
      if (child.nodeType !== Node.ELEMENT_NODE) return
      if (child.tagName === "TEMPLATE" && child.dataset.sc === "for") {
        const list = resolve(child.getAttribute("list").replace(/[{}]/g, "").trim(), scope) || []
        const as = child.getAttribute("as")
        return list.forEach((item) => draw(child.content, { ...scope, [as]: item }, into))
      }
      if (child.tagName === "TEMPLATE" && child.dataset.sc === "if") {
        if (resolve(child.getAttribute("value").replace(/[{}]/g, "").trim(), scope)) draw(child.content, scope, into)
        return
      }
      if (child.tagName === "DC-IMPORT") {
        const props = {}
        for (const { name, value } of child.attributes) if (name !== "name" && !name.startsWith("hint-")) props[name] = interpolate(value, scope)
        const host = document.createElement("div")
        into.appendChild(host)
        return mount(sources[child.getAttribute("name")], props, host)
      }
      const element = document.importNode(child, false)
      for (const { name } of [...element.attributes]) element.removeAttribute(name)
      for (const { name, value } of child.attributes) {
        if (name.startsWith("hint-")) continue
        setAttribute(element, name, value, scope)
      }
      draw(child.tagName === "TEMPLATE" ? child.content : child, scope, element)
      into.appendChild(element)
    })
  }

  function mount(source, props, host) {
    const component = new source.Component({ ...source.defaults, ...props })
    // ?state={"mode":"erro"} abre a prancheta nesse estado, para as capturas por estado.
    const state = host.parentElement === document.body && new URLSearchParams(location.search).get("state")
    if (state) component.state = { ...component.state, ...JSON.parse(state) }
    component.__draw = () => {
      const fragment = document.createDocumentFragment()
      draw(source.template.content, component.renderVals(), fragment)
      host.replaceChildren(fragment)
    }
    component.__draw()
  }

  window.addEventListener("DOMContentLoaded", async () => {
    const host = document.createElement("div")
    document.body.appendChild(host)
    if (location.protocol === "file:") {
      host.textContent = "Abra por HTTP a partir da raiz do repo: python3 -m http.server 8000 (ver .agents/references/revision/README.md)."
      return
    }
    const name = decodeURIComponent(location.pathname.split("/").pop()).replace(/\.dc\.html$/, "")
    mount(await load(name), {}, host)
  })
})()
