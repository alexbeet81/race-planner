import { Controller } from "@hotwired/stimulus"

// Live updates (ADR 0002): any save, a teammate's or this user's, refreshes the page by morphing it. Keep the field
// that has focus and every field this user has changed but not saved, except the fields being saved: the save's
// redirect back here should show what was stored. Fields, not forms: autosave sends one field of a form at a time.
export default class extends Controller {
  connect() {
    this.saving = new Set()
  }

  submitStart({ target, detail }) {
    const sent = detail.formSubmission.body
    for (const field of target.elements) if (sent.has(field.name)) this.saving.add(field)
  }

  // A save that failed renders nothing here, so its fields are protected again at once.
  submitEnd({ target, detail }) {
    if (!detail.success) for (const field of target.elements) this.saving.delete(field)
  }

  rendered() {
    this.saving.clear()
  }

  keepUnsaved(event) {
    const field = event.target
    if (!field.matches("input, select, textarea")) return // activeElement is <body> when nothing has focus
    if (!this.saving.has(field) && (field === document.activeElement || isUnsaved(field))) event.preventDefault()
  }
}

function isUnsaved(field) {
  if (field instanceof HTMLInputElement) {
    return ["checkbox", "radio"].includes(field.type) ? field.checked !== field.defaultChecked : field.value !== field.defaultValue
  }
  if (field instanceof HTMLTextAreaElement) return field.value !== field.defaultValue
  if (field instanceof HTMLSelectElement) {
    const initial = [ ...field.options ].findIndex((option) => option.defaultSelected)
    return field.selectedIndex !== Math.max(initial, 0)
  }
  return false
}
