import { Controller } from "@hotwired/stimulus"

// Availability lanes: a click paints one half-hour (the button's `to`). Pressing on one half-hour and letting go on
// another in the same lane paints everything between: the first goes as `from`.
export default class extends Controller {
  start(event) {
    this.first = event.target.closest("button[name=to]")
  }

  end(event) {
    const first = this.first
    const last = event.target.closest("button[name=to]")
    this.first = null
    if (!first || !last || first === last || first.form !== last.form) return // a click submits on its own

    last.form.elements.from.value = first.value
    last.form.requestSubmit(last)
  }
}
