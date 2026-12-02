// Contextual action help shared by catalog tables and cards.
// One delegated listener supports Turbo navigation and streamed rows without re-binding.
const ACTION_SELECTOR = [
  ".delta-table-action",
  ".catalog-list-icon-button",
  ".delta-table-actions :is(a, button, summary)[aria-label]",
  ".catalog-list-row-actions :is(a, button, summary)[aria-label]",
  ".promotion-row-actions :is(a, button, summary)[aria-label]",
  "main a[data-tooltip]",
  "main button[data-tooltip]",
  "main summary[data-tooltip]"
].join(", ")

const ROLE_PAGE = new RegExp("^/(?:system_roles|role_permissions)(?:/|$)")
const ROLE_SCOPE = [
  ".role-directory-workspace",
  ".role-editor-catalog",
  "[data-controller~='system-role-directory']",
  "[data-controller~='role-permissions']"
].join(", ")

export function installTableActionTooltips() {
  if (document.documentElement.dataset.tableActionTooltipsInstalled === "true") return
  document.documentElement.dataset.tableActionTooltipsInstalled = "true"

  let active = null
  let previousDescription = null
  let previousTitle = null
  let tooltip = null

  const controlFor = node => {
    if (!(node instanceof Element) || ROLE_PAGE.test(window.location.pathname)) return null
    const control = node.closest(ACTION_SELECTOR)
    if (!control || !control.matches("a, button, summary") || control.closest(ROLE_SCOPE)) return null
    return control
  }

  const captionFor = control => {
    const label = control.dataset.tooltip?.trim() ||
      control.getAttribute("title")?.trim() ||
      control.getAttribute("aria-label")?.trim()
    // Accessible names commonly include the record after the first colon.
    return label?.split(":", 1)[0]?.trim()
  }

  const hide = () => {
    if (active) {
      if (previousTitle !== null) active.setAttribute("title", previousTitle)
      if (previousDescription === null) active.removeAttribute("aria-describedby")
      else active.setAttribute("aria-describedby", previousDescription)
    }
    if (tooltip) tooltip.hidden = true
    active = null
    previousTitle = null
    previousDescription = null
  }

  const position = () => {
    if (!active || !active.isConnected || !tooltip || tooltip.hidden) return
    const rect = active.getBoundingClientRect()
    const popup = tooltip.getBoundingClientRect()
    const x = Math.max(8, Math.min(rect.left + rect.width / 2 - popup.width / 2,
                                    window.innerWidth - popup.width - 8))
    const above = rect.top >= popup.height + 14
    const y = above ? rect.top - popup.height - 9 : rect.bottom + 9
    tooltip.style.left = `${x}px`
    tooltip.style.top = `${Math.max(8, Math.min(y, window.innerHeight - popup.height - 8))}px`
    tooltip.dataset.placement = above ? "top" : "bottom"
  }

  const show = control => {
    if (!control) return
    if (control === active) return
    const caption = captionFor(control)
    if (!caption) { hide(); return }
    hide()
    tooltip ||= (() => {
      const node = document.createElement("div")
      node.id = "delta-action-tooltip"
      node.className = "delta-action-tooltip"
      node.setAttribute("role", "tooltip")
      node.hidden = true
      document.body.append(node)
      return node
    })()
    if (!tooltip.isConnected) document.body.append(tooltip)
    active = control
    previousTitle = control.getAttribute("title")
    previousDescription = control.getAttribute("aria-describedby")
    control.removeAttribute("title")
    const descriptions = [previousDescription, tooltip.id].filter(Boolean).join(" ")
    control.setAttribute("aria-describedby", descriptions)
    tooltip.textContent = caption
    tooltip.hidden = false
    position()
  }

  document.addEventListener("pointerover", event => show(controlFor(event.target)))
  document.addEventListener("pointerout", event => {
    if (active && !(event.relatedTarget instanceof Node && active.contains(event.relatedTarget))) hide()
  })
  document.addEventListener("focusin", event => show(controlFor(event.target)))
  document.addEventListener("focusout", event => {
    if (active && (event.target === active || active.contains(event.target))) hide()
  })
  document.addEventListener("pointerdown", hide)
  document.addEventListener("keydown", event => { if (event.key === "Escape") hide() })
  document.addEventListener("turbo:before-cache", hide)
  document.addEventListener("turbo:before-visit", hide)
  window.addEventListener("scroll", hide, true)
  window.addEventListener("resize", position)
}
