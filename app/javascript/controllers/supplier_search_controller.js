import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["error", "submitButton", "submitLabel", "advancedCount", "chips"]

  connect() {
    this.pending = null
    this.request = null
    this.requestNumber = 0
    this.updateAdvancedCount()
  }

  chipsTargetConnected() {
    this.updateAdvancedCount()
  }

  updateAdvancedCount() {
    if (!this.hasAdvancedCountTarget || !this.hasChipsTarget) return

    const count = Array.from(this.chipsTarget.querySelectorAll("[data-filter-key]"))
      .filter(chip => !["search", "status"].includes(chip.dataset.filterKey)).length
    this.advancedCountTarget.textContent = count
    this.advancedCountTarget.hidden = count === 0
  }

  setFiltering(filtering) {
    if (!this.hasSubmitButtonTarget || !this.hasSubmitLabelTarget) return

    const label = this.submitLabelTarget
    this.submitButtonTarget.disabled = filtering
    label.textContent = filtering ? label.dataset.filteringLabel : label.dataset.idleLabel
  }

  disconnect() {
    window.clearTimeout(this.pending)
    this.request?.abort()
    document.dispatchEvent(new CustomEvent('skeleton:end', {
      detail: { region: 'suppliers', requestId: this.requestNumber }
    }))
  }

  schedule(event) {
    if (event.type === "input" && !event.target.matches("input[type=search], input[type=number]")) return
    if (event.type === "change" && event.target.matches("input[type=search], input[type=number]")) return

    window.clearTimeout(this.pending)
    const delay = event.target.matches("input[type=search], input[type=number]") ? 400 : 100
    this.pending = window.setTimeout(() => this.refresh(), delay)
  }

  submit(event) {
    event.preventDefault()
    window.clearTimeout(this.pending)
    this.refresh()
  }

  resetDropdown(dropdown) {
    const value = dropdown.querySelector('[data-supplier-dropdown-target="value"]')
    if (!value) return

    value.value = dropdown.dataset.supplierDropdownDefaultValue ?? ""
    const options = Array.from(dropdown.querySelectorAll('button[data-option-value]'))
    const selected = options.find((option) => option.dataset.optionValue === value.value) || options[0]
    options.forEach((option) => option.setAttribute("aria-selected", String(option === selected)))
    const label = dropdown.querySelector('[data-supplier-dropdown-target="label"]')
    if (label && selected) {
      const content = selected.querySelector("[data-option-label]")
      label.replaceChildren(...Array.from(content?.childNodes || []).map(node => node.cloneNode(true)))
    }
    dropdown.open = false
  }

  removeFilter(event) {
    event.preventDefault()
    const key = event.currentTarget.dataset.filterKey
    this.element.querySelectorAll(`[name="${key}"]`).forEach((field) => {
      const dropdown = field.closest('[data-controller~="supplier-dropdown"]')
      if (dropdown) this.resetDropdown(dropdown)
      else field.value = ""
    })
    this.refresh()
  }

  clearFilters(event) {
    event.preventDefault()
    this.element.reset()
    this.element.querySelectorAll('input[type="number"], input[type="date"], input[type="search"]')
      .forEach((field) => { field.value = "" })
    this.element.querySelectorAll('[data-controller~="supplier-dropdown"]')
      .forEach((dropdown) => this.resetDropdown(dropdown))
    this.refresh()
  }

  retry(event) {
    event.preventDefault()
    this.refresh()
  }

  async refresh() {
    this.errorTarget?.classList.add('hidden')
    this.request?.abort()
    const request = new AbortController()
    this.request = request
    const requestId = ++this.requestNumber
    this.setFiltering(true)
    document.dispatchEvent(new CustomEvent('skeleton:begin', {
      detail: { region: 'suppliers', requestId }
    }))
    const url = new URL(this.element.action)
    const params = new URLSearchParams(new FormData(this.element))
    params.delete("page")
    url.search = params.toString()

    try {
      const response = await fetch(url, {
        headers: { Accept: "text/vnd.turbo-stream.html" },
        credentials: "same-origin",
        signal: request.signal
      })
      if (!response.ok) throw new Error(`Supplier filtering failed: ${response.status}`)
      const html = await response.text()
      if (request.signal.aborted || this.request !== request) return
      await window.Turbo.renderStreamMessage(html)
      window.history.replaceState(window.history.state, "", url)
      if (this.hasErrorTarget) this.errorTarget.classList.add("hidden")
    } catch (error) {
      if (error.name !== "AbortError" && this.request === request) {
        if (this.hasErrorTarget) this.errorTarget.classList.remove("hidden")
        console.error(error)
      }
    } finally {
      if (this.request === request) {
        this.request = null
        this.setFiltering(false)
        document.dispatchEvent(new CustomEvent('skeleton:end', {
          detail: { region: 'suppliers', requestId }
        }))
      }
    }
  }
}
