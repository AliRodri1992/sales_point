import { Controller } from "@hotwired/stimulus"

// Only read-only requests for this exact directory are promoted into its frame.
// Detail links, downloads, mutations and explicitly targeted modals stay untouched.
export default class extends Controller {
  static values = { path: String }

  sameDirectory(value) {
    if (!value) return false
    try {
      const target = new URL(value, window.location.href)
      const directory = new URL(this.pathValue, window.location.href)
      return target.origin === window.location.origin &&
        target.origin === directory.origin && target.pathname === directory.pathname &&
        !target.hash && (!target.searchParams.has('format') || target.searchParams.get('format') === 'html')
    } catch {
      return false
    }
  }

  canRoute(element) {
    const target = element.dataset.turboFrame
    return element.closest('turbo-frame') === this.element && (!target || target === "_top" || target === this.element.id) &&
      !element.closest('[data-turbo="false"]') && !element.hasAttribute("data-turbo-stream")
  }

  routeLink(event) {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey ||
        event.ctrlKey || event.shiftKey || event.altKey) return
    const link = event.target.closest("a[href]")
    if (!link || !this.element.contains(link) || !this.canRoute(link) ||
        link.hasAttribute("download") || link.dataset.turboMethod ||
        (link.target && link.target !== "_self") || !this.sameDirectory(link.href)) return
    link.dataset.turboFrame = this.element.id
    link.dataset.turboAction = 'advance'
  }

  routeForm(event) {
    if (event.defaultPrevented) return
    const form = event.target
    if (!form.matches("form") || !this.canRoute(form) ||
        form.querySelector('input[name="_method"]')) return
    const explicitTarget = event.submitter?.dataset?.turboFrame
    if (explicitTarget && explicitTarget !== "_top" && explicitTarget !== this.element.id) return
    const method = event.submitter?.getAttribute("formmethod") || form.method
    const target = event.submitter?.getAttribute("formtarget") || form.target
    const action = event.submitter?.getAttribute("formaction") || form.action
    if (method.toLowerCase() !== "get" || (target && target !== "_self") ||
        !this.sameDirectory(action)) return
    form.dataset.turboFrame = this.element.id
    form.dataset.turboAction = 'advance'
  }
}
