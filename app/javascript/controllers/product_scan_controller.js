import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["panel", "status", "external", "match", "preview", "sourceLink", "search"]

  connect() {
    this.messages = JSON.parse(this.panelTarget.dataset.messages)
  }

  disconnect() { this.request?.abort() }

  field(key) { return this.element.elements.namedItem(`product[${key}]`) }

  enter(event) {
    if (event.isComposing) return
    event.preventDefault()
    this.lookup()
  }

  reset() {
    this.request?.abort()
    this.externalTarget.hidden = true
    this.matchTarget.hidden = true
    this.previewTarget.hidden = true
    if (this.hasSearchTarget) this.searchTarget.hidden = true
    this.statusTarget.textContent = ""
    this.suggestions = null
  }

  lookup() { return this.scan(false) }

  external() { return this.scan(true) }

  async scan(external) {
    this.reset()
    const code = this.field("barcode").value.trim()
    if (!code) {
      this.field("barcode").focus()
      this.statusTarget.textContent = this.messages.empty
      return
    }
    const url = new URL(this.panelTarget.dataset.url, window.location.origin)
    url.searchParams.set("code", code)
    if (external) url.searchParams.set("source", "open_food_facts")
    const request = new AbortController()
    this.request = request
    this.statusTarget.textContent = this.messages.loading
    try {
      const response = await fetch(url, { headers: { Accept: "application/json" }, signal: request.signal })
      if (!response.ok) throw new Error()
      const result = await response.json()
      if (request.signal.aborted || code !== this.field("barcode").value.trim()) return
      this.statusTarget.textContent = [this.messages[result.state], result.label].filter(Boolean).join(" · ")
      this.externalTarget.hidden = !(result.external || result.state === "unavailable")
      if (this.hasSearchTarget) this.searchTarget.hidden = result.state === "existing"
      if (result.url) {
        this.matchTarget.href = result.url
        this.matchTarget.hidden = false
      }
      if (result.state === "suggestions") this.preview(code, result.fields)
    } catch {
      if (request.signal.aborted) return
      this.statusTarget.textContent = this.messages.unavailable
      this.externalTarget.hidden = !external
    }
  }

  preview(code, fields) {
    this.suggestions = fields
    this.scannedCode = code
    this.sourceLinkTarget.href = `https://world.openfoodfacts.org/product/${code}`
    for (const row of this.previewTarget.querySelectorAll("[data-suggestion]")) {
      const key = row.dataset.suggestion
      const value = fields[key]
      row.hidden = !value
      row.querySelector("input").checked = false
      const output = row.querySelector("[data-value]")
      output.replaceChildren()
      if (!value) continue
      if (key === "open_food_facts_image") {
        const image = new Image(96)
        image.alt = ""
        image.referrerPolicy = "no-referrer"
        image.src = value
        output.append(image)
      } else {
        output.textContent = value
      }
    }
    this.previewTarget.hidden = false
  }

  apply() {
    if (!this.suggestions || this.field("barcode").value.trim() !== this.scannedCode) return
    const selected = this.previewTarget.querySelectorAll("[data-suggestion]:not([hidden]) input:checked")
    if (!selected.length) {
      this.statusTarget.textContent = this.messages.select
      return
    }
    for (const input of selected) {
      const key = input.closest("[data-suggestion]").dataset.suggestion
      if (key === "open_food_facts_image") {
        this.dispatch("use-photo", { detail: { url: this.suggestions[key] } })
      }
      this.field(key).value = this.suggestions[key]
      this.field(key).dispatchEvent(new Event("input", { bubbles: true }))
    }
    this.field("open_food_facts_code").value = this.scannedCode
    this.previewTarget.hidden = true
    this.statusTarget.textContent = this.messages.applied
  }
}
