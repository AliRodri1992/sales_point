import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.refresh()
  }

  refresh() {
    const value = (name) => this.element.querySelector(`[name="demo_request[${name}]"]`)?.value || ""
    const contact = value("status") === "contacted" || Boolean(value("contacted_at"))
    const mandatory = {
      status: true,
      scheduled_at: value("status") === "scheduled",
      contact_channel: contact,
      contact_outcome: contact,
      next_follow_up_at: Boolean(value("next_action").trim()),
      next_action: Boolean(value("next_follow_up_at"))
    }
    this.element.querySelectorAll("[data-demo-workflow-field]").forEach((field) => {
      const required = Boolean(mandatory[field.dataset.demoWorkflowField])
      field.querySelector("[data-demo-workflow-required]").hidden = !required
      field.querySelectorAll("input, select, textarea, button[aria-haspopup='listbox']").forEach((control) => {
        control.setAttribute("aria-required", String(required))
      })
    })
  }
}
