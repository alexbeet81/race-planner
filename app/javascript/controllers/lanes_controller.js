import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { presenceId } from "controllers/presence_controller"

// Availability Lanes. The tool row and the clock switch change the page in place and keep the choice in the URL, so a
// reload (or a live refresh's morph) keeps it. A click (or Enter) on a Stint selects it (yellow outline) and shows it
// in the side panel.
// Paint tools: pressing a half-hour colours it, and moving along the lane colours everything back to it, either way
// round. Letting go saves the run once (`from`, `to`, status) in the background; a failed save puts the colours back.
// Stints tool: drag a Stint block to another lane (pointer events, not HTML drag and drop). Over a lane it says whether
// that Driver is open for the Stint. The drop moves the block at once and saves one Stint update in the background; a
// failed save moves it back.
// Edit lock (ADR 0003): pressing a half-hour, or starting a Stint drag (past DRAG_PX, so selecting one doesn't lock
// the lanes), takes the Race's lock without waiting, and pings it every 3 s while held; the save releases it, and a
// drag dropped without a save gives it up. Losing the lock undoes the edit. While another tab holds it the lanes dim and refuse to start an edit.
const DRAG_PX = 5
const capitalize = (text) => text[0].toUpperCase() + text.slice(1)

export default class extends Controller {
  static targets = ["unassign"]
  static values = { colours: Object, lock: String, holder: String } // slot classes by status ("clear" is not set); the lock's URL and holder

  choose({ params: { tool } }) {
    this.tool = tool
    this.element.dataset.tool = tool
    this.press("tool", tool)
    this.element.querySelectorAll("button[name=to]").forEach((slot) => slot.disabled = tool === "stints")
    if (tool !== "stints") this.element.querySelectorAll("input[name=status]").forEach((input) => input.value = tool)
    this.remember("tool", tool)
  }

  clock({ params: { clock } }) {
    this.clockChosen = clock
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

  // A page loaded for an earlier URL (a save's catch-up, a live refresh) would undo a tool or clock picked since.
  morphed() {
    if (this.tool) this.choose({ params: { tool: this.tool } })
    if (this.clockChosen) this.clock({ params: { clock: this.clockChosen } })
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
    this.edit.locking = this.takeLock()
  }

  takeLock() {
    this.keepAlive = setInterval(() => request(this.lockValue, { method: "PATCH" }), 3000)
    return request(this.lockValue, { method: "POST" })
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
    if (!(this.edit || this.drag) || event.target.getAttribute("action") !== "refresh") return
    event.preventDefault()
    this.held = true
  }

  // A Stint drag (Stints tool): our own pointer drag, so it works the same in every browser. Under DRAG_PX it's a click.
  grab(event) {
    if (event.button !== 0 || this.drag || this.lockedOut) return
    const block = event.currentTarget
    this.drag = { block, x: event.clientX, y: event.clientY, home: block.parentElement, colour: block.style.backgroundColor }
    block.setPointerCapture(event.pointerId)
  }

  move(event) {
    const drag = this.drag
    if (!drag || drag.saving) return
    const [ dx, dy ] = [ event.clientX - drag.x, event.clientY - drag.y ]
    if (!drag.moving && Math.hypot(dx, dy) < DRAG_PX) return
    if (!drag.moving) drag.locking = this.takeLock()
    drag.moving = true
    drag.block.style.transform = `translate(${dx}px, ${dy}px)`
    drag.block.style.zIndex = 50
    const lane = this.laneAt(event.clientY)
    if (lane === drag.lane) return
    this.unlight(drag.lane)
    drag.lane = lane
    this.label(lane, event)
  }

  laneAt(y) {
    return [ ...this.element.querySelectorAll("[data-lane]") ].find((lane) => {
      const { top, bottom } = lane.getBoundingClientRect()
      return y >= top && y < bottom
    })
  }

  // The lane lights up in the Driver's Availability colour for the Stint; a label above the block says it too.
  label(lane, event) {
    const { block } = this.drag
    const stint = block.dataset.stint
    let text = ""
    if (lane?.dataset.driverId) {
      const status = JSON.parse(block.dataset.verdicts)[lane.dataset.driverId]
      lane.dataset.drop = status
      lane.classList.add(...this.laneColours(status))
      lane.querySelector("[data-verdict]").textContent = status === "open" ? "Open: drop here" : `${capitalize(status)} for Stint ${stint}`
      text = `${lane.dataset.lane}: ${status}`
    } else if (lane) {
      text = `Stint ${stint} will need a Driver`
    }
    if (!this.dragLabel) {
      this.dragLabel = Object.assign(document.createElement("p"), { className: "fixed z-50 -translate-y-full rounded bg-zinc-950 px-1.5 font-body text-xs text-white pointer-events-none" })
      this.dragLabel.dataset.dragLabel = ""
    }
    this.dragLabel.textContent = text
    this.dragLabel.hidden = !text
    const { left, top } = block.getBoundingClientRect()
    Object.assign(this.dragLabel.style, { left: `${left}px`, top: `${top - 4}px` })
    this.element.append(this.dragLabel)
  }

  async drop() {
    const drag = this.drag
    if (!drag || drag.saving) return
    clearInterval(this.keepAlive)
    this.unlight(drag.lane)
    this.dragLabel?.remove()
    Object.assign(drag.block.style, { transform: "", zIndex: "" })
    const lane = drag.moving ? drag.lane : null
    const track = lane?.querySelector("[data-track]")
    if (!track || track === drag.home) {
      if (drag.locking) drag.locking.then(() => request(this.lockValue, { method: "DELETE" }))
      this.drag = null
      return
    }
    drag.saving = true
    this.place(drag.block, track, lane.dataset.colour)
    this.dispatch("saving", { prefix: "lanes" })
    const body = new FormData()
    body.set("stint[driver_id]", lane.dataset.driverId)
    body.set("lanes", 1)
    let response = await drag.locking
    if (response.ok) response = await request(drag.block.dataset.url, { method: "PATCH", body, headers: { Accept: "application/json" } })
    if (!response.ok) this.place(drag.block, drag.home, drag.colour)
    this.dispatch("saved", { prefix: "lanes", detail: { ok: response.ok, conflict: response.status === 409 } })
    this.drag = null
    if (response.ok || this.held) Turbo.visit(location.href, { action: "replace" }) // counts, warnings and the Undo toast catch up
    this.held = false
  }

  place(block, track, colour) {
    track.append(block)
    block.style.backgroundColor = colour
  }

  unlight(lane) {
    if (!lane?.dataset.drop) return
    lane.classList.remove(...this.laneColours(lane.dataset.drop))
    lane.removeAttribute("data-drop")
    lane.querySelector("[data-verdict]").textContent = ""
  }

  laneColours(status) {
    return this.coloursValue[status === "not set" ? "clear" : status].split(" ")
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
