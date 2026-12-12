import { Controller } from "@hotwired/stimulus"

// Copies the source field's value to the clipboard and says so on the button.
export default class extends Controller {
  static targets = ["source", "button"]
  static values = { copied: String }

  copy() {
    this.sourceTarget.select()
    navigator.clipboard?.writeText(this.sourceTarget.value) // missing outside a secure context: the selection is left for Ctrl+C
    this.buttonTarget.textContent = this.copiedValue
  }
}
