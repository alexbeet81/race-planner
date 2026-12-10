import { Controller } from "@hotwired/stimulus"

// Availability on a phone: a tapped half-hour submits as `to`. With "Fill a range" on, the first tap is held
// back and sent as `from` with the second.
export default class extends Controller {
  static targets = [ "from", "range", "hint" ]

  tap(event) {
    if (!this.rangeTarget.checked) {
      this.fromTarget.value = ""
    } else if (this.first) {
      this.fromTarget.value = this.first.value
    } else {
      event.preventDefault()
      this.first = event.submitter
      this.first.classList.add("ring-2", "ring-inset", "ring-sky-400")
      this.hintTarget.textContent = "Now tap the last half-hour"
    }
  }

  reset() {
    this.first?.classList.remove("ring-2", "ring-inset", "ring-sky-400")
    this.first = null
    this.hintTarget.textContent = ""
  }
}
