import { Controller } from "@hotwired/stimulus"

// Sends only the changed field, so teammates editing different fields of one Stint both keep theirs.
// Saves are queued: Turbo cancels a submission still in flight when the next one starts.
let queue = Promise.resolve()
export const savesSettled = () => queue
const SETTLE_MS = 10000 // give up waiting on a save's refresh after this

export default class extends Controller {
  static targets = [ "status" ]
  static values = { texts: Object } // its wording, from en.yml (autosave_data)

  save({ target }) {
    if (!target.name) return
    this.show(this.textsValue.saving, "saving")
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
            this.show(this.textsValue.saved, "saved")
            field.removeAttribute("aria-invalid")
            // Once the save's own changes are drawn: a redirect loads the page, Availability gets its parts
            document.addEventListener(detail.fetchResponse.redirected ? "turbo:load" : "parts:rendered", resolve, { once: true })
          } else {
            const reason = await detail.fetchResponse?.responseText
            this.refused(field, reason || this.textsValue.unreachable)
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
    this.show(this.textsValue.notSaved.replace("%{reason}", () => reason), "refused")
  }

  show(text, state) {
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = text
    this.statusTarget.dataset.state = state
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
