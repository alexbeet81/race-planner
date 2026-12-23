import { Controller } from "@hotwired/stimulus"

// A Stint's bottom sheet on a phone (its form autosaves), and the Share modal; both stay open through the refresh.
export default class extends Controller {
  static targets = [ "dialog" ]

  open() {
    this.dialogTarget.showModal()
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
