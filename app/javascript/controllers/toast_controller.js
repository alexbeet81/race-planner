import { Controller } from "@hotwired/stimulus"

// Fades the toast out after a few seconds, then removes it.
export default class extends Controller {
  connect() {
    this.timer = setTimeout(() => {
      this.element.classList.add("opacity-0")
      this.timer = setTimeout(() => this.element.remove(), 500)
    }, 6000)
  }

  disconnect() {
    clearTimeout(this.timer)
  }
}
