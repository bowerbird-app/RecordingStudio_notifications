import assert from "node:assert/strict"
import { test } from "node:test"
import PollingController from "../../app/javascript/recording_studio_notifications/controllers/notification_polling_controller.js"

const MENU_URL = "/notifications/notifications/menu.json"

function element(tag, attributes = {}) {
  const node = {
    tag,
    attrs: { ...attributes },
    children: [],
    parent: null,
    textContent: "",
    className: attributes.class || "",
    _html: "",
    listeners: new Map(),
    getAttribute(name) {
      return Object.prototype.hasOwnProperty.call(this.attrs, name) ? this.attrs[name] : null
    },
    setAttribute(name, value) {
      this.attrs[name] = String(value)
    },
    addEventListener(type, handler) {
      const list = this.listeners.get(type) || []
      list.push(handler)
      this.listeners.set(type, list)
    },
    removeEventListener(type, handler) {
      this.listeners.set(type, (this.listeners.get(type) || []).filter((item) => item !== handler))
    },
    click() {
      ;(this.listeners.get("click") || []).forEach((handler) => handler())
    },
    get parentElement() {
      return this.parent
    },
    get nextSibling() {
      if (!this.parent) return null
      const index = this.parent.children.indexOf(this)
      return this.parent.children[index + 1] || null
    },
    appendChild(child) {
      if (child.parent) {
        child.parent.children = child.parent.children.filter((item) => item !== child)
      }
      child.parent = this
      child.isConnected = this.isConnected
      this.children.push(child)
      return child
    },
    insertBefore(child, before) {
      if (child.parent) {
        child.parent.children = child.parent.children.filter((item) => item !== child)
      }
      child.parent = this
      child.isConnected = this.isConnected
      const index = this.children.indexOf(before)
      if (index === -1) this.children.push(child)
      else this.children.splice(index, 0, child)
      return child
    },
    isConnected: true,
    remove() {
      if (!this.parent) return
      this.parent.children = this.parent.children.filter((child) => child !== this)
      this.parent = null
      this.isConnected = false
    },
    querySelector(selector) {
      if (selector.startsWith(":scope > ")) {
        const direct = selector.slice(":scope > ".length)
        return this.children.find((child) => matches(child, direct)) || null
      }

      return walk(this).find((child) => matches(child, selector)) || null
    }
  }

  Object.defineProperty(node, "innerHTML", {
    get() {
      return this._html
    },
    set(value) {
      this._html = String(value)
    }
  })

  return node
}

function walk(node) {
  const found = []
  for (const child of node.children) {
    found.push(child, ...walk(child))
  }
  return found
}

function matches(node, selector) {
  if (selector === "button[aria-haspopup='dialog']") {
    return node.tag === "button" && node.getAttribute("aria-haspopup") === "dialog"
  }
  if (selector === "[data-controller~='flat-pack--popover']") {
    return (node.getAttribute("data-controller") || "").split(/\s+/).includes("flat-pack--popover")
  }
  if (selector === "div") return node.tag === "div"
  if (selector === ".sr-only") return (node.attrs.class || "").split(/\s+/).includes("sr-only")
  if (selector === "span[aria-hidden='true']") {
    return node.tag === "span" && node.getAttribute("aria-hidden") === "true"
  }
  return false
}

function bellShell() {
  const button = element("button", {
    "aria-haspopup": "dialog",
    "aria-expanded": "false",
    "aria-label": "Notifications, 3 unread"
  })
  const label = element("span", { class: "sr-only" })
  label.textContent = "Notifications"
  const badge = element("span", { "aria-hidden": "true" })
  badge.textContent = "3"
  button.appendChild(label)
  button.appendChild(badge)

  const panel = element("div")
  panel.innerHTML = "<div class=\"fp-spinner\">Loading notifications</div>"
  const popover = element("div", { "data-controller": "flat-pack--popover" })
  popover.appendChild(panel)
  popover.appendChild(element("div"))

  const content = element("div")
  content.appendChild(button)
  content.appendChild(popover)

  const loading = element("template")
  loading.innerHTML = "<div class=\"fp-spinner\">Loading notifications</div>"

  return { button, panel, popover, content, loading }
}

function controllerFor({ countKnown = true, count = 3 } = {}) {
  const shell = bellShell()
  const controller = new PollingController()
  controller.hasContentTarget = true
  controller.hasLoadingTarget = true
  controller.hasLimitValue = true
  controller.contentTarget = shell.content
  controller.loadingTarget = shell.loading
  controller.urlValue = MENU_URL
  controller.limitValue = 5
  controller.countKnownValue = countKnown
  controller.hasCountValue = countKnown
  controller.countValue = count
  controller.overflowValue = "9+"
  return { controller, ...shell }
}

function installBrowser(fetch) {
  const timers = []
  const listeners = new Map()
  globalThis.window = {
    location: { origin: "http://example.test" },
    setInterval(callback) {
      timers.push(callback)
      return timers.length
    },
    setTimeout(callback, delay) {
      return globalThis.setTimeout(callback, delay)
    },
    clearInterval() {}
  }
  globalThis.fetch = fetch
  globalThis.document = {
    visibilityState: "visible",
    body: element("body"),
    createElement(tag) {
      return element(tag)
    },
    addEventListener(type, handler) {
      const list = listeners.get(type) || []
      list.push(handler)
      listeners.set(type, list)
    },
    removeEventListener(type, handler) {
      listeners.set(type, (listeners.get(type) || []).filter((item) => item !== handler))
    },
    setVisibility(state) {
      this.visibilityState = state
      ;(listeners.get("visibilitychange") || []).forEach((handler) => handler())
    }
  }
  globalThis.DOMParser = class {
    parseFromString() {
      const popover = element("div", { "data-controller": "flat-pack--popover" })
      popover.innerHTML = "<div>Unread one</div>"
      const root = element("div")
      root.appendChild(popover)
      return root
    }
  }
  return timers
}

function jsonResponse(body) {
  return {
    ok: true,
    json: async () => body
  }
}

async function flush() {
  await new Promise((resolve) => setTimeout(resolve, 0))
}

test("connect does not request the menu when the badge was server rendered", async () => {
  const calls = []
  const timers = installBrowser(async (url) => {
    calls.push(String(url))
    return jsonResponse({ unread_count: 3 })
  })
  const { controller } = controllerFor({ countKnown: true, count: 3 })

  controller.connect()
  await flush()

  assert.deepEqual(calls, [])
  assert.equal(timers.length, 0)
})

test("connect requests the count once when the badge was not server rendered", async () => {
  const calls = []
  const timers = installBrowser(async (url) => {
    calls.push(String(url))
    return jsonResponse({ unread_count: 4 })
  })
  const { controller, button } = controllerFor({ countKnown: false, count: 0 })

  controller.connect()
  await flush()

  assert.equal(calls.length, 1)
  assert.match(calls[0], /count_only=1/)
  assert.doesNotMatch(calls[0], /menu_html/)
  assert.doesNotMatch(calls[0], /limit=/)
  assert.equal(button.getAttribute("aria-label"), "Notifications, 4 unread")
  assert.equal(button.querySelector(":scope > span[aria-hidden='true']").textContent, "4")
  assert.equal(timers.length, 0)
})

test("a hidden tab makes no count request", async () => {
  const calls = []
  const timers = installBrowser(async (url) => {
    calls.push(String(url))
    return jsonResponse({ unread_count: 4 })
  })
  document.visibilityState = "hidden"
  const { controller } = controllerFor({ countKnown: false, count: 0 })

  controller.connect()
  document.setVisibility("hidden")
  await flush()

  assert.deepEqual(calls, [])
  assert.equal(timers.length, 0)
})

test("becoming visible requests the count once and not the menu", async () => {
  const calls = []
  const timers = installBrowser(async (url) => {
    calls.push(String(url))
    return jsonResponse({ unread_count: 3, menu_html: "<div>should not be used</div>" })
  })
  const { controller, panel } = controllerFor()
  panel.innerHTML = "already loaded"
  document.visibilityState = "hidden"

  controller.connect()
  await flush()
  assert.deepEqual(calls, [])

  document.setVisibility("visible")
  await flush()

  assert.equal(calls.length, 1)
  assert.match(calls[0], /count_only=1/)
  assert.equal(panel.innerHTML, "already loaded")
  assert.equal(timers.length, 0)
})

test("the first open loads the menu and a later open does not when the count is unchanged", async () => {
  const calls = []
  let release
  installBrowser(async (url) => {
    calls.push(String(url))
    await new Promise((resolve) => {
      release = resolve
    })
    return jsonResponse({
      unread_count: 3,
      menu_html: "<div data-controller=\"flat-pack--popover\"><div>Unread one</div></div>"
    })
  })
  const { controller, button, panel, popover } = controllerFor()
  button.addEventListener("click", () => button.setAttribute("aria-expanded", "true"))

  controller.connect()
  button.click()
  await flush()
  assert.equal(panel.innerHTML, "<div class=\"fp-spinner\">Loading notifications</div>")
  release()
  await flush()

  assert.equal(calls.length, 1)
  assert.match(calls[0], /limit=5/)
  assert.doesNotMatch(calls[0], /count_only/)
  assert.equal(popover.innerHTML, "<div>Unread one</div>")

  button.setAttribute("aria-expanded", "false")
  button.click()
  await flush()

  assert.equal(calls.length, 1)
})

test("the next open loads the menu again after the count changes", async () => {
  const calls = []
  let release
  installBrowser(async (url) => {
    calls.push(String(url))
    if (calls.length > 1) {
      await new Promise((resolve) => {
        release = resolve
      })
    }
    return jsonResponse({
      unread_count: Number(new URL(url, "http://example.test").searchParams.get("limit") ? 3 : 4),
      menu_html: "<div data-controller=\"flat-pack--popover\"><div>Unread one</div></div>"
    })
  })
  const { controller, button, panel } = controllerFor()

  controller.connect()
  button.addEventListener("click", () => button.setAttribute("aria-expanded", "true"))
  button.click()
  await flush()
  assert.equal(calls.length, 1)

  controller.countValue = 4
  panel.innerHTML = "<div>Unread one</div>"
  button.setAttribute("aria-expanded", "false")
  button.click()
  await flush()
  assert.equal(panel.innerHTML, "<div class=\"fp-spinner\">Loading notifications</div>")
  release()
  await flush()

  assert.equal(calls.length, 2)
  assert.doesNotMatch(calls[1], /count_only/)
})

test("opening the bell parks the popover on document.body and disconnect puts it back", async () => {
  installBrowser(async () => jsonResponse({ unread_count: 3, menu_html: "<div></div>" }))
  const { controller, button, popover, content } = controllerFor()
  button.addEventListener("click", () => button.setAttribute("aria-expanded", "true"))

  controller.connect()
  assert.equal(popover.parent, content)

  button.click()
  assert.equal(popover.parentElement, document.body)
  await flush()
  assert.equal(content.querySelector("[data-controller~='flat-pack--popover']"), null)

  controller.disconnect()
  assert.equal(popover.parentElement, content)
  assert.equal(content.querySelector("[data-controller~='flat-pack--popover']"), popover)
})

test("closing the bell does not request the menu", async () => {
  const calls = []
  installBrowser(async (url) => {
    calls.push(String(url))
    return jsonResponse({ unread_count: 3, menu_html: "<div></div>" })
  })
  const { controller, button } = controllerFor()

  controller.connect()
  button.setAttribute("aria-expanded", "true")
  button.addEventListener("click", () => button.setAttribute("aria-expanded", "false"))
  button.click()
  await flush()

  assert.deepEqual(calls, [])
})

test("becoming visible sends the page root and revalidates with the previous etag", async () => {
  const calls = []
  installBrowser(async (url, options) => {
    calls.push({ url: String(url), headers: options?.headers || {} })
    if (options?.headers?.["If-None-Match"]) return { ok: false, status: 304, headers: { get() { return null } } }

    return {
      ok: true,
      status: 200,
      headers: { get(name) { return name === "ETag" ? "W/\"count-1\"" : null } },
      json: async () => ({ unread_count: 2 })
    }
  })
  const { controller, button } = controllerFor({ countKnown: false, count: 0 })
  controller.hasRootIdValue = true
  controller.rootIdValue = "11111111-1111-1111-1111-111111111111"

  controller.connect()
  await flush()

  assert.equal(calls.length, 1)
  assert.match(calls[0].url, /count_only=1/)
  assert.match(calls[0].url, /root_recording_id=11111111-1111-1111-1111-111111111111/)
  assert.equal(button.getAttribute("aria-label"), "Notifications, 2 unread")

  document.setVisibility("hidden")
  await flush()
  assert.equal(calls.length, 1)

  document.setVisibility("visible")
  await flush()

  assert.equal(calls.length, 2)
  assert.equal(calls[1].headers["If-None-Match"], "W/\"count-1\"")
  assert.equal(button.getAttribute("aria-label"), "Notifications, 2 unread")
  assert.equal(button.querySelector(":scope > span[aria-hidden='true']").textContent, "2")
})

test("a failed menu request leaves the spinner and the next open tries again", async () => {
  const calls = []
  installBrowser(async (url) => {
    calls.push(String(url))
    return { ok: false }
  })
  const { controller, button, panel } = controllerFor()
  button.addEventListener("click", () => button.setAttribute("aria-expanded", "true"))

  controller.connect()
  button.click()
  await flush()

  assert.equal(calls.length, 1)
  assert.equal(panel.innerHTML, "<div class=\"fp-spinner\">Loading notifications</div>")
  assert.equal(panel.innerHTML.includes("No recent notifications"), false)

  button.setAttribute("aria-expanded", "false")
  button.click()
  await flush()

  assert.equal(calls.length, 2)
  assert.equal(panel.innerHTML, "<div class=\"fp-spinner\">Loading notifications</div>")
})
