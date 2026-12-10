import { Controller } from "@hotwired/stimulus"

// Autosave a form (ADR 0002): a select or checkbox saves on change, a text or number field on blur or Enter,
// and Esc puts back the last saved value. Each save sends only the changed field, so two teammates editing
// different fields of one Stint both keep theirs (last write wins per field).
// Saves run one at a time: Turbo cancels a form submission still in flight when the next one starts.
let queue = Promise.resolve()
const SETTLE_MS = 10000 // give up waiting on a save's refresh after this

export default class extends Controller {
  static targets = [ "status" ]

  save({ target }) {
    if (!target.name) return
    this.show("Saving…")
    queue = queue.then(() => this.submit(target))
  }

  keydown(event) {
    const field = event.target
    if (event.key === "Enter" && field instanceof HTMLInputElement && field.type !== "checkbox") {
      event.preventDefault() // no implicit submission of the whole form
      field.blur() // saves through its change event
    } else if (event.key === "Escape") {
      restore(field)
    }
  }

  // Sends `field` (and its date/time partner, or a checkbox's hidden 0) by disabling every other model field
  // while Turbo reads the form, which it does synchronously in requestSubmit.
  submit(field) {
    const form = this.element
    const group = groupOf(field.name)
    const others = [ ...form.elements ].filter((el) => el.name?.includes("[") && !el.disabled && groupOf(el.name) !== group)
    others.forEach((el) => el.disabled = true)
    try {
      if (!form.reportValidity()) return this.refused(field, field.validationMessage)
      return new Promise((resolve) => {
        setTimeout(resolve, SETTLE_MS)
        form.addEventListener("turbo:submit-end", async ({ detail }) => {
          if (detail.success) {
            this.show("Saved")
            field.removeAttribute("aria-invalid")
            document.addEventListener("turbo:load", resolve, { once: true }) // after the save's own refresh
          } else {
            const reason = await detail.fetchResponse?.responseText
            this.refused(field, reason || "Couldn't reach the server")
            resolve()
          }
        }, { once: true })
        form.requestSubmit()
      })
    } finally {
      others.forEach((el) => el.disabled = false)
    }
  }

  refused(field, reason) {
    field.setAttribute("aria-invalid", "true")
    this.show(`Not saved: ${reason}`)
  }

  show(text) {
    if (this.hasStatusTarget) this.statusTarget.textContent = text
  }
}

// Typed parts of one value save together: a date and time (actual_end_date/_time), a duration's hours/minutes/seconds.
function groupOf(name) {
  return name.replace(/_(date|time|hours|minutes|seconds)\]$/, "]")
}

function restore(field) {
  if (field instanceof HTMLSelectElement) {
    for (const option of field.options) option.selected = option.defaultSelected
  } else if (field.type === "checkbox") {
    field.checked = field.defaultChecked
  } else if ("defaultValue" in field) {
    field.value = field.defaultValue
  }
}
