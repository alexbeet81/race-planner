import { Controller } from "@hotwired/stimulus"

// The Share modal's two choices and its hidden password; sheet_controller opens and closes the dialog.
export default class extends Controller {
  static targets = [ "choice", "password", "shownPassword", "toggle" ]
  static values = { confirm: String, show: String, hide: String }

  choose({ target }) {
    if (target.value === "0" && !confirm(this.confirmValue)) return this.choiceTarget.reset()
    this.shown = false // a fresh password starts hidden
    this.choiceTarget.requestSubmit()
  }

  submitted({ detail }) {
    if (!detail.success) this.choiceTarget.reset()
  }

  toggle() {
    this.shown = !this.shown
    this.render()
  }

  // Also after each live refresh, which puts the mask back.
  render() {
    if (!this.hasPasswordTarget) return
    this.shownPasswordTarget.textContent = this.shown ? this.passwordTarget.value : "••••-••••"
    this.toggleTarget.textContent = this.shown ? this.hideValue : this.showValue
  }
}
