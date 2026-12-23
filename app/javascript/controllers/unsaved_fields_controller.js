import { Controller } from "@hotwired/stimulus"

// A morph keeps the focused field and every unsaved change, but not fields being saved: their redirect
// should show what was stored. Fields, not forms, because autosave sends one field at a time.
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

  // A frame reloads after the page has rendered, so its own fields stay "being saved" until it has.
  rendered({ target }) {
    const frame = target.closest("turbo-frame")
    for (const field of this.saving) if (field.closest("turbo-frame") === frame) this.saving.delete(field)
  }

  // The Availability page's answer to a save covers the page and the frame in one go.
  partsRendered() {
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
