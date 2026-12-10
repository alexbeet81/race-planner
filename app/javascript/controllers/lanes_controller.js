import { Controller } from "@hotwired/stimulus"

// Availability lanes: a click paints one half-hour (the button's `to`). Pressing on one half-hour and letting go on
// another in the same lane paints everything between: the first goes as `from`.
// Stints tool: drag a Stint block to another lane. Over a lane it says whether that Driver is open for the Stint;
// the drop presses that Driver's button in the Stint's side panel (an ordinary Stint update).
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

  pick(event) {
    this.dragged = event.currentTarget
    event.dataTransfer.effectAllowed = "move"
  }

  over(event) {
    if (!this.dragged) return
    event.preventDefault() // allows the drop
    const lane = event.currentTarget
    const verdict = lane.querySelector("[data-verdict]")
    const status = JSON.parse(this.dragged.dataset.verdicts)[lane.dataset.driverId]
    if (verdict) verdict.textContent = `${status[0].toUpperCase()}${status.slice(1)} for Stint ${this.dragged.dataset.stint}`
  }

  leave(event) {
    if (!event.currentTarget.contains(event.relatedTarget)) this.clearVerdicts()
  }

  drop(event) {
    if (!this.dragged) return
    event.preventDefault()
    document.getElementById(`assign_${this.dragged.dataset.stint}_${event.currentTarget.dataset.driverId}`)?.click()
    this.dropped()
  }

  dropped() {
    this.dragged = null
    this.clearVerdicts()
  }

  clearVerdicts() {
    this.element.querySelectorAll("[data-verdict]").forEach((verdict) => verdict.textContent = "")
  }
}
