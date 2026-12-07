const { test } = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function setup() {
  const source = fs.readFileSync(
    path.resolve(__dirname, "../../app/javascript/controllers/catalog_frame_controller.js"), "utf8"
  ).replace('import { Controller } from "@hotwired/stimulus"', "")
    .replace("export default class extends Controller", "class CatalogFrame extends Controller")
  const Klass = vm.runInNewContext(source + "\nCatalogFrame", {
    Controller: class {}, URL, window: { location: { href: "https://delta.example/admin/promotions", origin: "https://delta.example" } }
  })
  const controller = new Klass()
  const frame = { id: "promotions_list", contains: () => true }
  controller.element = frame
  controller.pathValue = "/admin/promotions"
  const element = (options = {}) => ({
    dataset: {}, href: "/admin/promotions?page=2", action: "/admin/promotions",
    method: "get", target: "", matches: () => true, querySelector: () => null,
    hasAttribute: () => false,
    closest: (selector) => selector === "turbo-frame" ? frame : null,
    ...options
  })
  const click = (link, options = {}) => controller.routeLink({
    button: 0, target: { closest: () => link }, ...options
  })
  const submit = (form, options = {}) => controller.routeForm({ target: form, ...options })
  return { controller, element, click, submit }
}

test("only same-origin HTML directory navigation is routed", () => {
  const { controller, element, click } = setup()
  const link = element()
  click(link)
  assert.equal(link.dataset.turboFrame, "promotions_list")
  assert.equal(link.dataset.turboAction, "advance")
  for (const href of ["/admin/promotions/1", "/admin/promotions/new", "/admin/promotions?format=csv",
    "/admin/promotions#filters", "https://other.example/admin/promotions"]) {
    const candidate = element({ href })
    click(candidate)
    assert.equal(candidate.dataset.turboFrame, undefined)
  }
  assert.equal(controller.sameDirectory("/admin/promotions?status=active"), true)
})

test("preserves downloads, mutations, modal targets, nested frames and modified clicks", () => {
  const { element, click } = setup()
  const cases = [
    element({ hasAttribute: name => name === "download" }),
    element({ dataset: { turboMethod: "delete" } }),
    element({ dataset: { turboFrame: "modal" } }),
    element({ closest: () => ({ id: "nested" }) }),
    element({ target: "_blank" })
  ]
  cases.forEach(link => {
    const previous = link.dataset.turboFrame
    click(link)
    assert.equal(link.dataset.turboFrame, previous)
  })
  const modified = element()
  click(modified, { ctrlKey: true })
  assert.equal(modified.dataset.turboFrame, undefined)
})

test("only read-only forms are scoped; writes and method overrides remain untouched", () => {
  const { element, submit } = setup()
  const filter = element()
  submit(filter)
  assert.equal(filter.dataset.turboFrame, "promotions_list")
  assert.equal(filter.dataset.turboAction, "advance")
  for (const form of [element({ method: "post" }), element({ querySelector: () => ({}) }),
    element({ action: "/admin/promotions/1" })]) {
    submit(form)
    assert.equal(form.dataset.turboFrame, undefined)
  }
  const overridden = element()
  submit(overridden, { submitter: { dataset: {}, getAttribute: name => name === "formmethod" ? "post" : null } })
  assert.equal(overridden.dataset.turboFrame, undefined)
})
