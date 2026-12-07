const { test } = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function setup(hasRecords = false) {
  const source = fs.readFileSync(
    path.resolve(__dirname, "../../app/javascript/controllers/skeleton_loading_controller.js"), "utf8"
  ).replace('import { Controller } from "@hotwired/stimulus"', "")
    .replace("export default class extends Controller", "class SkeletonLoadingController extends Controller")
  const timers = new Map()
  let nextTimer = 0
  const win = {
    setTimeout(callback, delay) {
      const id = ++nextTimer
      timers.set(id, { callback, delay })
      return id
    },
    clearTimeout(id) { timers.delete(id) }
  }
  const Controller = class {}
  const Klass = vm.runInNewContext(source + "\nSkeletonLoadingController", { Controller, window: win })
  const controller = new Klass()
  const attributes = {}
  const placeholderAttributes = {}
  controller.element = { setAttribute(k, v) { attributes[k] = v } }
  controller.contentTarget = {
    hidden: false,
    querySelector() { return hasRecords ? {} : null }
  }
  controller.placeholderTarget = {
    hidden: true,
    setAttribute(k, v) { placeholderAttributes[k] = v }
  }
  controller.indicatorTarget = { hidden: true }
  controller.statusTarget = { hidden: true }
  controller.errorTarget = { hidden: true }
  controller.hasContentTarget = true
  controller.hasPlaceholderTarget = true
  controller.hasIndicatorTarget = true
  controller.hasStatusTarget = true
  controller.hasErrorTarget = true
  controller.regionValue = "products"
  controller.delayValue = 140
  controller.maxSkeletonDurationValue = 4000
  controller.connect()
  const advance = (milliseconds) => {
    for (const [id, timer] of [...timers]) {
      if (timer.delay <= milliseconds && timers.has(id)) {
        timers.delete(id)
        timer.callback()
      }
    }
  }
  return { controller, timers, attributes, placeholderAttributes, advance }
}

test("initial empty region briefly displays a decorative skeleton", () => {
  const app = setup()
  app.controller.begin({ detail: { region: "products", requestId: 1 } })
  assert.equal(app.controller.contentTarget.hidden, false)
  app.advance(140)
  assert.equal(app.controller.placeholderTarget.hidden, false)
  assert.equal(app.controller.contentTarget.hidden, true)
  assert.equal(app.placeholderAttributes["aria-hidden"], "true")
  app.advance(4000)
  assert.equal(app.controller.placeholderTarget.hidden, true)
  assert.equal(app.controller.contentTarget.hidden, false)
  assert.equal(app.controller.indicatorTarget.hidden, false)
  assert.equal(app.controller.statusTarget.hidden, false)
  assert.equal(app.attributes["aria-busy"], "true")
  app.controller.finish({ detail: { region: "products", requestId: 1 } })
  assert.equal(app.attributes["aria-busy"], "false")
  assert.equal(app.controller.indicatorTarget.hidden, true)
})

test("existing rows remain available during refresh instead of displaying skeletons", () => {
  const app = setup(true)
  app.controller.begin({ detail: { region: "products" } })
  app.advance(140)
  assert.equal(app.controller.contentTarget.hidden, false)
  assert.equal(app.controller.placeholderTarget.hidden, true)
  assert.equal(app.controller.indicatorTarget.hidden, false)
  app.controller.clear()
  assert.equal(app.timers.size, 0)
})

test("quick responses and errors clear all pending animation timers", () => {
  const app = setup()
  app.controller.begin({ detail: { region: "products" } })
  app.controller.finish({ detail: { region: "products" } })
  app.advance(4000)
  assert.equal(app.controller.placeholderTarget.hidden, true)
  assert.equal(app.timers.size, 0)
  app.controller.begin({ detail: { region: "products" } })
  app.advance(140)
  app.controller.showError()
  assert.equal(app.controller.errorTarget.hidden, false)
  assert.equal(app.controller.placeholderTarget.hidden, true)
  assert.equal(app.timers.size, 0)
})

test("stale completion does not replace newer loading state", () => {
  const app = setup()
  app.controller.begin({ detail: { region: "products", requestId: 10 } })
  app.controller.begin({ detail: { region: "products", requestId: 11 } })
  app.controller.finish({ detail: { region: "products", requestId: 10 } })
  assert.equal(app.controller.loading, true)
  app.controller.finish({ detail: { region: "products", requestId: 11 } })
  assert.equal(app.controller.loading, false)
})

test("top-level document submissions do not trigger a local purchase skeleton", () => {
  const app = setup()
  const frame = { id: "products", getAttribute: () => "_top" }
  const form = { dataset: {}, closest: (selector) => selector === "turbo-frame" ? frame : null }
  assert.equal(app.controller.related(form), false)
  form.dataset.turboFrame = "products"
  assert.equal(app.controller.related(form), true)
  form.dataset.turboFrame = "_top"
  assert.equal(app.controller.related(form), false)
  assert.equal(app.controller.related(frame), true)
})
