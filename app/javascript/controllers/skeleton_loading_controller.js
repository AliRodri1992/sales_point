import { Controller } from "@hotwired/stimulus"

// Scoped loading state: preserve existing records during refreshes, and only
// display the skeleton when there is no usable content yet.
export default class extends Controller {
  static targets = ["content", "placeholder", "status", "error", "indicator"]
  static values = {
    region: String,
    delay: { type: Number, default: 140 },
    // Structural placeholders are a short-lived preview, not a long-running loader.
    maxSkeletonDuration: { type: Number, default: 4000 }
  }

  connect() {
    this.activeRequestId = null
    this.loading = false
    this.lastURL = null
    if (this.hasPlaceholderTarget) this.placeholderTarget.setAttribute("aria-hidden", "true")
  }

  disconnect() {
    this.clear()
  }

  begin(event) {
    if (event.detail?.region !== this.regionValue) return

    this.cancelPending()
    // A new request must not inherit a visible placeholder from an older one.
    if (this.hasContentTarget) this.contentTarget.hidden = false
    if (this.hasPlaceholderTarget) this.placeholderTarget.hidden = true
    if (this.hasIndicatorTarget) this.indicatorTarget.hidden = true
    this.loading = true
    this.activeRequestId = event.detail.requestId ?? null
    this.element.setAttribute("aria-busy", "true")
    if (this.hasErrorTarget) this.errorTarget.hidden = true
    if (this.hasStatusTarget) this.statusTarget.hidden = false

    if (!this.hasContentTarget || !this.hasPlaceholderTarget) return
    const hasRecords = this.contentTarget.querySelector(
      "tbody tr, [data-supplier-mobile-card], [data-skeleton-record], [data-role-card], .catalog-list-mobile-card"
    )
    this.showTimer = window.setTimeout(() => {
      if (!this.loading) return
      if (hasRecords) {
        if (this.hasIndicatorTarget) this.indicatorTarget.hidden = false
        return
      }
      this.contentTarget.hidden = true
      this.placeholderTarget.hidden = false
      // Once the short skeleton phase expires, retain an unobtrusive status
      // instead of keeping an animated placeholder visible indefinitely.
      this.expireTimer = window.setTimeout(() => {
        if (!this.loading) return
        this.placeholderTarget.hidden = true
        this.contentTarget.hidden = false
        if (this.hasIndicatorTarget) this.indicatorTarget.hidden = false
      }, this.maxSkeletonDurationValue)
    }, this.delayValue)
  }

  finish(event) {
    if (event?.detail?.region && event.detail.region !== this.regionValue) return
    if (event?.detail?.requestId != null &&
        event.detail.requestId !== this.activeRequestId) return
    this.clear()
  }

  clear() {
    this.cancelPending()
    this.loading = false
    this.activeRequestId = null
    this.element.setAttribute("aria-busy", "false")
    if (this.hasStatusTarget) this.statusTarget.hidden = true
    if (this.hasIndicatorTarget) this.indicatorTarget.hidden = true
    if (this.hasContentTarget) this.contentTarget.hidden = false
    if (this.hasPlaceholderTarget) this.placeholderTarget.hidden = true
  }

  cancelPending() {
    window.clearTimeout(this.showTimer)
    window.clearTimeout(this.expireTimer)
  }

  related(target) {
    if (target?.id === this.regionValue) return true
    const frame = target?.closest?.("turbo-frame")
    const formFrame = target?.dataset?.turboFrame ||
      target?.closest?.("form[data-turbo-frame]")?.dataset?.turboFrame
    if (formFrame) return formFrame === this.regionValue
    return frame?.id === this.regionValue && frame.getAttribute?.("target") !== "_top"
  }

  turboStart(event) {
    if (!this.related(event.target)) return
    this.lastURL = event.detail?.url?.toString() || null
    this.begin({ detail: { region: this.regionValue } })
  }

  turboFinish(event) {
    if (event.target?.id !== this.regionValue) return
    this.clear()
    if (this.hasErrorTarget) this.errorTarget.hidden = true
  }

  turboError(event) {
    if (!this.related(event.target)) return
    this.showError()
  }

  turboMissing(event) {
    if (event.target?.id !== this.regionValue) return
    event.preventDefault()
    this.showError()
  }

  showError() {
    this.clear()
    if (this.hasErrorTarget) this.errorTarget.hidden = false
  }

  retry() {
    const frame = this.hasContentTarget ? this.contentTarget.querySelector("turbo-frame") : null
    if (!frame || !this.lastURL) return
    if (this.hasErrorTarget) this.errorTarget.hidden = true
    frame.src = this.lastURL
  }
}
