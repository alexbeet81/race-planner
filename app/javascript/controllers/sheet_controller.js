import { Controller } from "@hotwired/stimulus"

// A Stint's bottom sheet on a phone: each change saves at once, and the sheet stays open through the refresh.
export default class extends Controller {
  static targets = [ "dialog" ]

  open() {
    this.dialogTarget.showModal()
  }

  // Selects and checkboxes change on pick; a number field on blur or Enter.
  save({ target }) {
    target.form.requestSubmit()
  }

  // Blurring first fires the change of a half-typed Pace Adjustment, so it saves.
  done() {
    document.activeElement?.blur()
    this.dialogTarget.close()
  }

  // The refresh renders the sheet closed; keep it as this user left it.
  keepOpen(event) {
    if (event.detail.attributeName === "open") event.preventDefault()
  }
}
