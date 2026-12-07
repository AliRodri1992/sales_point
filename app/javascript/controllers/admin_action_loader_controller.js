import { Controller } from "@hotwired/stimulus"

// Only block the entire view for full-page navigation or explicitly scoped actions.
// Turbo Frame refreshes keep their local skeletons and remain interactive.
export default class extends Controller {
  static targets = ["message", "dismiss"]
  static values = {
    defaultMessage: String,
    slowMessage: String,
    longMessage: String
  }

  connect() {
    this.onVisit = (event) => {
      if (event.defaultPrevented || !event.detail?.url) return
      const next = new URL(event.detail.url, location.href)
      const current = new URL(location.href)
      if (next.origin !== current.origin || (next.pathname === current.pathname &&
          next.search === current.search && next.hash)) return
      // A frame promoted to browser history is not a full-page operation.
      const frameVisit = Array.from(document.querySelectorAll('turbo-frame[data-purchase-async-frame="true"][busy]'))
        .some((frame) => frame.src && new URL(frame.src, location.href).href === next.href)
      if (frameVisit) return
      this.start(this.defaultMessageValue)
    }
    this.onClick = (event) => {
      // Only native, explicitly non-Turbo navigations need a click fallback.
      // Bubble phase allows other handlers to prevent a drawer/modal action.
      if (event.defaultPrevented || event.button !== 0 || event.metaKey ||
          event.ctrlKey || event.shiftKey || event.altKey) return
      const link = event.target.closest('a[href][data-turbo="false"], [data-loading-scope] a[href][data-turbo="false"]')
      if (!link || link.hasAttribute("download") || link.target === "_blank" ||
          link.matches('a[data-action~="supplier-calendar#edit"]')) return
      const url = new URL(link.href, location.href)
      if (url.origin !== location.origin || (url.pathname === location.pathname &&
          url.search === location.search && url.hash)) return
      this.start(link.dataset.loadingMessage || this.defaultMessageValue)
    }
    this.onSubmit = (event) => {
      if (event.defaultPrevented || event.target.dataset.turbo !== "false") return
      if (this.shouldBlockForm(event.target)) {
        this.start(event.target.dataset.loadingMessage || this.defaultMessageValue)
      }
    }
    this.onTurboSubmitStart = (event) => {
      const form = event.target.matches("form") ? event.target : event.detail?.formSubmission?.formElement
      if (form && this.shouldBlockForm(form)) {
        this.start(form.dataset.loadingMessage || this.defaultMessageValue)
      }
    }
    this.onExternal = (event) => {
      if (event.detail?.active === false) this.stop()
      else this.start(event.detail?.message || this.defaultMessageValue)
    }
    this.onStop = () => this.stop()

    document.addEventListener("turbo:before-visit", this.onVisit)
    document.addEventListener("click", this.onClick)
    document.addEventListener("submit", this.onSubmit)
    document.addEventListener("turbo:submit-start", this.onTurboSubmitStart)
    document.addEventListener("turbo:submit-end", this.onStop)
    document.addEventListener("turbo:before-render", this.onStop)
    document.addEventListener("turbo:before-cache", this.onStop)
    document.addEventListener("turbo:load", this.onStop)
    document.addEventListener("turbo:fetch-request-error", this.onStop)
    document.addEventListener("admin:action-loading", this.onExternal)
    window.addEventListener("pageshow", this.onStop)
  }

  disconnect() {
    document.removeEventListener("turbo:before-visit", this.onVisit)
    document.removeEventListener("click", this.onClick)
    document.removeEventListener("submit", this.onSubmit)
    document.removeEventListener("turbo:submit-start", this.onTurboSubmitStart)
    document.removeEventListener("turbo:submit-end", this.onStop)
    document.removeEventListener("turbo:before-render", this.onStop)
    document.removeEventListener("turbo:before-cache", this.onStop)
    document.removeEventListener("turbo:load", this.onStop)
    document.removeEventListener("turbo:fetch-request-error", this.onStop)
    document.removeEventListener("admin:action-loading", this.onExternal)
    window.removeEventListener("pageshow", this.onStop)
    this.stop()
  }

  shouldBlockForm(form) {
    const frame = form.closest("turbo-frame")
    const target = form.dataset.turboFrame || frame?.getAttribute("target") || frame?.id
    if (target && target !== "_top") return false
    return !!form.dataset.loadingMessage ||
      (!!form.closest("[data-loading-scope]") && form.method.toLowerCase() !== "get")
  }

  start(message) {
    this.clearTimers()
    if (this.hasMessageTarget) this.messageTarget.textContent = message || this.defaultMessageValue
    if (this.hasDismissTarget) {
      this.dismissTarget.hidden = true
      this.dismissTarget.classList.add("hidden")
    }
    this.element.setAttribute("aria-busy", "true")
    this.showDelay = window.setTimeout(() => { this.element.hidden = false }, 160)
    this.slowTimer = window.setTimeout(() => {
      if (this.hasMessageTarget) this.messageTarget.textContent = this.slowMessageValue
    }, 10000)
    // Keep the overlay visible while a request is in flight, but allow the
    // user to dismiss it if a network operation stalls. Dismissing does not
    // cancel the request or incorrectly claim completion.
    this.dismissTimer = window.setTimeout(() => {
      if (this.hasDismissTarget) {
        this.dismissTarget.hidden = false
        this.dismissTarget.classList.remove("hidden")
      }
    }, 30000)
    this.longTimer = window.setTimeout(() => {
      if (this.hasMessageTarget) this.messageTarget.textContent = this.longMessageValue
    }, 120000)
  }

  clearTimers() {
    window.clearTimeout(this.showDelay)
    window.clearTimeout(this.slowTimer)
    window.clearTimeout(this.dismissTimer)
    window.clearTimeout(this.longTimer)
  }

  stop() {
    this.clearTimers()
    this.element.hidden = true
    this.element.setAttribute("aria-busy", "false")
    if (this.hasDismissTarget) {
      this.dismissTarget.hidden = true
      this.dismissTarget.classList.add("hidden")
    }
  }
}
