import { Controller } from "@hotwired/stimulus"

// Live updates (ADR 0002): any save, a teammate's or this user's, refreshes the page by morphing it. Keep every
// field this user has changed but not saved, except in the form being saved: its redirect back here should show
// what was stored.
export default class extends Controller {
  connect() {
    this.saving = new Set()
  }

  submitStart({ target }) {
    this.saving.add(target)
  }

  // A save that failed renders nothing here, so its form is protected again at once.
  submitEnd({ target, detail }) {
    if (!detail.success) this.saving.delete(target)
  }

  rendered() {
    this.saving.clear()
  }

  keepUnsaved(event) {
    const field = event.target
    if (!this.saving.has(field.form) && isUnsaved(field)) event.preventDefault()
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
