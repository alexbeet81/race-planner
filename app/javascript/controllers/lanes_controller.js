import { Controller } from "@hotwired/stimulus"

// Availability Lanes. The tool row and the clock switch change the page in place and keep the choice in the URL, so a
// reload (or a live refresh's morph) keeps it. A click on a Stint selects it (yellow outline).
// Paint tools: a click paints one half-hour (the button's `to`). Pressing on one half-hour and letting go on
// another in the same lane paints everything between: the first goes as `from`.
// Stints tool: drag a Stint block to another lane. Over a lane it says whether that Driver is open for the Stint;
// the drop presses that Driver's button in the Stint's side panel (an ordinary Stint update).
export default class extends Controller {
  static targets = ["unassign"]

  choose({ params: { tool } }) {
    this.element.dataset.tool = tool
    this.press("tool", tool)
    this.element.querySelectorAll("button[name=to]").forEach((slot) => slot.disabled = tool === "stints")
    if (tool !== "stints") this.element.querySelectorAll("input[name=status]").forEach((input) => input.value = tool)
    this.remember("tool", tool)
  }

  clock({ params: { clock } }) {
    this.element.dataset.clock = clock
    this.press("clock", clock)
    const local = clock === "local" ? clock : ""
    this.element.querySelectorAll("input[name=clock]").forEach((input) => input.value = local)
    this.remember("clock", local)
  }

  press(kind, value) {
    this.element.querySelectorAll(`[data-lanes-${kind}-param]`).forEach((button) =>
      button.setAttribute("aria-pressed", button.getAttribute(`data-lanes-${kind}-param`) === value))
  }

  remember(key, value) {
    const url = new URL(location.href)
    value ? url.searchParams.set(key, value) : url.searchParams.delete(key)
    history.replaceState(history.state, "", url) // keeps Turbo's restoration state
  }

  confirmUnassign() {
    this.unassignTarget.showModal()
  }

  closeUnassign() {
    this.unassignTarget.close()
  }

  select(event) {
    this.selected = event.currentTarget.dataset.stint
    this.reselect()
  }

  reselect() { // a morph drops data-selected
    this.element.querySelectorAll("[data-stint]").forEach((stint) => stint.toggleAttribute("data-selected", stint.dataset.stint === this.selected))
  }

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
