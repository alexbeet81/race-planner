import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { presenceId } from "controllers/presence_controller"

// Availability Lanes. The tool row and the clock switch change the page in place and keep the choice in the URL, so a
// reload (or a live refresh's morph) keeps it. A click (or Enter) on a Stint selects it (yellow outline) and shows it
// in the side panel.
// Paint tools: pressing a half-hour colours it, and moving along the lane colours everything back to it, either way
// round. Letting go saves the run once (`from`, `to`, status) in the background; a failed save puts the colours back.
// Stints tool: drag a Stint block to another lane. Over a lane it says whether that Driver is open for the Stint;
// the drop presses that Driver's button in the Stint's side panel (an ordinary Stint update).
// Edit lock (ADR 0003): pressing takes the Race's lock without waiting, and pings it every 3 s while held; the save
// releases it. Losing the lock undoes the edit. While another tab holds it the lanes dim and refuse to start an edit.
export default class extends Controller {
  static targets = ["unassign"]
  static values = { colours: Object, lock: String, holder: String } // slot classes by status ("clear" is not set); the lock's URL and holder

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

  reselect() { // a morph drops data-selected and data-locked, and hides the panel again
    this.holderValueChanged()
    this.element.querySelectorAll("[data-stint]").forEach((stint) => stint.toggleAttribute("data-selected", stint.dataset.stint === this.selected))
    this.element.querySelectorAll("[data-stint-panel]").forEach((panel) => panel.hidden = panel.dataset.stintPanel !== this.selected)
    this.element.querySelector("[data-stint-panel-empty]").hidden = Boolean(this.selected)
  }

  lock({ detail: { locked, unlocked } }) {
    if (locked) this.holderValue = locked
    else if (unlocked === this.holderValue) this.holderValue = ""
  }

  holderValueChanged() {
    this.element.toggleAttribute("data-locked", this.lockedOut)
  }

  get lockedOut() {
    return Boolean(this.holderValue) && this.holderValue !== presenceId
  }

  // A paint edit: colour from the pressed half-hour to the one under the pointer, then one save on release.
  start(event) {
    const slot = event.target.closest("button[name=to]")
    if (!slot || slot.disabled || event.button !== 0 || this.edit || this.lockedOut) return
    const slots = [ ...slot.form.querySelectorAll("button[name=to]") ]
    this.edit = { form: slot.form, slots, was: slots.map((it) => it.dataset.status), first: slot, last: slot, status: this.element.dataset.tool }
    this.draw()
    this.edit.locking = request(this.lockValue, { method: "POST" })
    this.keepAlive = setInterval(() => request(this.lockValue, { method: "PATCH" }), 3000)
  }

  extend(event) {
    const slot = event.target.closest("button[name=to]")
    if (!this.edit || this.edit.saving || slot?.form !== this.edit.form) return
    this.edit.last = slot
    this.draw()
  }

  key(event) { // Enter or Space on a half-hour; a mouse click was already handled by start/end
    if (event.detail !== 0) return
    this.start({ target: event.target, button: 0 })
    this.end()
  }

  draw() {
    const { slots, was, first, last, status } = this.edit
    const [ from, to ] = [ slots.indexOf(first), slots.indexOf(last) ].sort((a, b) => a - b)
    slots.forEach((slot, i) => this.colour(slot, i >= from && i <= to ? status : was[i]))
  }

  colour(slot, status) {
    slot.classList.remove(...Object.values(this.coloursValue).flatMap((classes) => classes.split(" ")))
    slot.classList.add(...this.coloursValue[status].split(" "))
    slot.dataset.status = status
    const label = slot.getAttribute("aria-label").replace(/[^:]*$/, ` ${status === "clear" ? "Not set" : status[0].toUpperCase() + status.slice(1)}`)
    slot.setAttribute("aria-label", label)
    slot.title = label
  }

  async end() {
    const edit = this.edit
    if (!edit || edit.saving) return
    edit.saving = true
    clearInterval(this.keepAlive)
    const body = new FormData(edit.form)
    body.set("from", edit.first.value)
    body.set("to", edit.last.value)
    body.set("status", edit.status)
    this.dispatch("saving", { prefix: "lanes" })
    let response = await edit.locking
    if (response.ok) response = await request(edit.form.action, { method: "POST", body, headers: { Accept: "application/json" } })
    if (!response.ok) edit.slots.forEach((slot, i) => this.colour(slot, edit.was[i]))
    this.dispatch("saved", { prefix: "lanes", detail: { ok: response.ok, conflict: response.status === 409 } })
    this.edit = null
    if (this.held) Turbo.visit(location.href, { action: "replace" }) // a refresh, morphed like the live one
    this.held = false
  }

  // A live refresh during an edit would redraw the lanes under the pointer: hold it until the save lands. Replayed as
  // a visit, not the refresh itself, because Turbo debounces refreshes into our own save's, which it ignores.
  hold(event) {
    if (!this.edit || event.target.getAttribute("action") !== "refresh") return
    event.preventDefault()
    this.held = true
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

// Never throws: a network failure is a failed response (status 0), never mistaken for a lock conflict (409). Turbo's
// fetch tags the request so this tab ignores the live refresh its own save causes; X-Presence-Id names the tab.
export async function request(url, { headers, ...options }) {
  const csrf = document.querySelector("meta[name=csrf-token]")?.content
  try {
    return await Turbo.fetch(url, { ...options, headers: { ...headers, "X-Presence-Id": presenceId, "X-CSRF-Token": csrf } })
  } catch {
    return { ok: false, status: 0 }
  }
}
