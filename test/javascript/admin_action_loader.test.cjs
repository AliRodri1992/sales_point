const { test } = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const path = require("node:path")

function setup(busyFrames = []) {
  const source = fs.readFileSync(
    path.resolve(__dirname, "../../app/javascript/controllers/admin_action_loader_controller.js"), "utf8"
  ).replace('import { Controller } from "@hotwired/stimulus"', "")
    .replace("export default class extends Controller", "class AdminActionLoader extends Controller")
  const listeners = new Map()
  const timers = new Map()
  let nextTimer = 0
  const document = {
    querySelectorAll() { return busyFrames },
    addEventListener(type, callback) { listeners.set(type, callback) },
    removeEventListener(type) { listeners.delete(type) }
  }
  const window = {
    addEventListener() {},
    removeEventListener() {},
    setTimeout(callback, delay) { const id = ++nextTimer; timers.set(id, { callback, delay }); return id },
    clearTimeout(id) { timers.delete(id) }
  }
  const location = { href: "https://delta.example/admin/products", origin: "https://delta.example" }
  const Controller = class {}
  const Klass = vm.runInNewContext(source + "\nAdminActionLoader", {
    Controller, document, window, location, URL
  })
  const attributes = {}
  const messageTarget = { textContent: "" }
  const classNames = new Set(["hidden"])
  const dismissTarget = {
    hidden: true,
    classList: {
      add(name) { classNames.add(name) },
      remove(name) { classNames.delete(name) }
    }
  }
  const controller = new Klass()
  controller.element = {
    hidden: true,
    setAttribute(name, value) { attributes[name] = value }
  }
  controller.hasMessageTarget = true
  controller.hasDismissTarget = true
  controller.messageTarget = messageTarget
  controller.dismissTarget = dismissTarget
  controller.defaultMessageValue = "Procesando"
  controller.slowMessageValue = "Tarda más de lo habitual"
  controller.longMessageValue = "Consulta el resultado"
  controller.connect()
  return {
    controller, listeners, timers, attributes, messageTarget, dismissTarget,
    advance(ms) {
      for (const [id, timer] of [...timers]) {
        if (timer.delay <= ms && timers.has(id)) { timers.delete(id); timer.callback() }
      }
    }
  }
}

test("full-page Turbo navigation starts loading, fragment-only visit does not", () => {
  const app = setup()
  app.listeners.get("turbo:before-visit")({
    defaultPrevented: false,
    detail: { url: "https://delta.example/admin/promotions" }
  })
  app.advance(160)
  assert.equal(app.controller.element.hidden, false)
  assert.equal(app.attributes["aria-busy"], "true")
  app.controller.stop()
  app.listeners.get("turbo:before-visit")({
    defaultPrevented: false,
    detail: { url: "https://delta.example/admin/products#filters" }
  })
  assert.equal(app.timers.size, 0)
  assert.equal(app.controller.element.hidden, true)
  app.controller.disconnect()
})

test("only full-page form submissions qualify for blocking overlay", () => {
  const app = setup()
  const form = (frame, scope, method = "post", explicitTarget) => ({
    dataset: { loadingMessage: "", turboFrame: explicitTarget },
    method,
    closest(selector) {
      if (selector === "turbo-frame") return frame ? { id: "purchase_origin", getAttribute: () => frame === "_top" ? "_top" : null } : null
      if (selector === "[data-loading-scope]") return scope ? {} : null
      return null
    }
  })
  assert.equal(app.controller.shouldBlockForm(form(true, true)), false)
  assert.equal(app.controller.shouldBlockForm(form(false, true, "get")), false)
  assert.equal(app.controller.shouldBlockForm(form(false, true)), true)
  assert.equal(app.controller.shouldBlockForm(form(false, false)), false)
  assert.equal(app.controller.shouldBlockForm(form("_top", true)), true)
  assert.equal(app.controller.shouldBlockForm(form("_top", true, "get", "purchase_origin")), false)
  assert.equal(app.controller.shouldBlockForm(form(true, true, "post", "_top")), true)
  app.controller.disconnect()
})

test("slow requests keep loading visible and offer dismiss without cancellation", () => {
  const app = setup()
  app.controller.start("Guardando")
  app.advance(160)
  app.advance(10000)
  assert.equal(app.messageTarget.textContent, "Tarda más de lo habitual")
  app.advance(30000)
  assert.equal(app.controller.element.hidden, false)
  assert.equal(app.dismissTarget.hidden, false)
  app.advance(120000)
  assert.equal(app.messageTarget.textContent, "Consulta el resultado")
  app.controller.stop()
  assert.equal(app.controller.element.hidden, true)
  assert.equal(app.timers.size, 0)
  assert.equal(app.attributes["aria-busy"], "false")
  app.controller.disconnect()
})

test("prevented visits do not show a full-screen overlay", () => {
  const app = setup()
  app.listeners.get("turbo:before-visit")({
    defaultPrevented: true,
    detail: { url: "https://delta.example/admin/promotions" }
  })
  assert.equal(app.timers.size, 0)
  app.controller.disconnect()
})

test("promoted purchase frame navigation does not show the global overlay", () => {
  const url = "https://delta.example/admin/purchase_orders?status=draft"
  const app = setup([{ src: url }])
  app.listeners.get("turbo:before-visit")({ defaultPrevented: false, detail: { url } })
  assert.equal(app.timers.size, 0)
  app.listeners.get("turbo:before-visit")({
    defaultPrevented: false, detail: { url: "https://delta.example/admin/purchase_orders/new" }
  })
  app.advance(160)
  assert.equal(app.controller.element.hidden, false)
  app.controller.disconnect()
})
