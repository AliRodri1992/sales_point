const { test } = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

test("category sorting follows empty and populated Turbo results", () => {
  const file = path.resolve(__dirname, "../../app/javascript/controllers/categories_search_controller.js")
  const source = fs.readFileSync(file, "utf8")
    .replace('import { Controller } from "@hotwired/stimulus"', "")
    .replace("export default class extends Controller", "class CategoriesSearch extends Controller")
  const currentUrl = "https://delta.example/admin/categories"
  const Controller = class {}
  const Klass = vm.runInNewContext(source + "\nCategoriesSearch", {
    Controller, URL, window: {
      location: { href: currentUrl },
      history: { state: null, replaceState() {} }
    }
  })
  const klass = new Klass()
  const styles = new Set()
  const sortControl = {
    hidden: false,
    classList: { toggle(value, active) { if (active) styles.add(value); else styles.delete(value) } }
  }
  const sortInput = { value: "name" }
  const direction = { value: "asc" }
  const mobileSort = { value: "name:asc", options: [{ value: "name:asc" }] }
  const fields = {
    "[data-categories-sort-control]": sortControl,
    "#category_sort": sortInput,
    "#category_direction": direction,
    "#category_mobile_sort": mobileSort
  }
  klass.element = { querySelector(selector) { return fields[selector] ?? null } }
  klass.filteredUrl = () => new URL(currentUrl)

  const directory = {
    dataset: {
      categoriesHasRecords: "false",
      categoriesCurrentSort: "name",
      categoriesCurrentDirection: "asc",
      categoriesCurrentPage: "1"
    }
  }
  const frame = {
    querySelector(selector) { return selector === ".categories-directory" ? directory : null }
  }

  klass.syncResults(frame)
  assert.equal(sortControl.hidden, true)
  assert.equal(styles.has("hidden"), true)

  directory.dataset.categoriesHasRecords = "true"
  klass.syncResults(frame)
  assert.equal(sortControl.hidden, false)
  assert.equal(styles.has("hidden"), false)

  directory.dataset.categoriesHasRecords = "false"
  klass.syncResults(frame)
  assert.equal(sortControl.hidden, true)
})
