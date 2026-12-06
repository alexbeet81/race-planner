// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// Live updates (ADR 0002): a teammate's change refreshes this page by morphing it. Keep any field this user
// has changed but not saved; everything else takes the new values. Not during the user's own save, whose
// redirect back here should show what was saved.
let saving = false
addEventListener("turbo:submit-start", () => { saving = true })
addEventListener("turbo:render", () => { saving = false })
addEventListener("turbo:before-morph-element", (event) => {
  if (!saving && isUnsaved(event.target)) event.preventDefault()
})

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
