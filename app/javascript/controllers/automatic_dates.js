// Progressive enhancement for date fields, including dynamically added forms.
// Preserve the native input, its name, existing event listeners and keyboard editing.
const SELECTOR = 'form input:is([type="date"], [type="datetime-local"])'

let sequence = 0

function enhance(root) {
  const template = document.getElementById("delta-date-template")
  if (!template) return
  const inputs = []
  if (root.matches?.(SELECTOR)) inputs.push(root)
  root.querySelectorAll?.(SELECTOR).forEach(input => inputs.push(input))

  for (const input of inputs) {
    if (!input.isConnected || input.closest('[data-controller~="promotion-date"], [data-date-enhancement="off"], .swal2-container')) continue
    if (input.hasAttribute("data-native-date")) continue

    const wrapper = template.content.firstElementChild.cloneNode(true)
    const panel = wrapper.querySelector('[data-promotion-date-target="panel"]')
    const trigger = wrapper.querySelector('[data-promotion-date-target="trigger"]')
    let id
    do { id = `delta-date-calendar-${++sequence}` } while (document.getElementById(id))
    panel.id = id
    trigger.setAttribute("aria-controls", id)
    const time = wrapper.querySelector('[data-promotion-date-target="time"]')
    time.id = `${id}-time`
    wrapper.querySelector(".promotion-date-time label").htmlFor = time.id
    if (input.type === "date") wrapper.dataset.promotionDatePlaceholderValue = wrapper.dataset.datePlaceholder
    input.before(wrapper)
    wrapper.prepend(input)
  }
}

function start() {
  if (!document.body) return
  enhance(document.body)
  if (start.body === document.body) return
  start.observer?.disconnect()
  start.body = document.body
  start.observer = new MutationObserver(records => {
    for (const record of records) {
      for (const node of record.addedNodes) {
        if (node.nodeType === Node.ELEMENT_NODE) enhance(node)
      }
    }
  })
  start.observer.observe(document.body, { childList: true, subtree: true })
}

export function installAutomaticDates() {
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start, { once: true })
  else start()
  document.addEventListener("turbo:load", start)
}
