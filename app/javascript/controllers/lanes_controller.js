import { Turbo } from "@hotwired/turbo-rails"
import { EditLockController, request } from "controllers/edit_lock"

// Availability Lanes on desktop: Set Availability by dragging along a lane, Assign by dragging a Stint to a lane.
// Each edit draws at once, takes the edit lock (ADR 0003) and saves on let go; a failed save is undone.
const DRAG_PX = 5
// A dragged Stint's verdict for the lane under it: its colour. What it says comes from the verdicts value.
const VERDICT_COLOURS = {
  open: "var(--color-green-300)",
  tentative: "var(--color-yellow-400)",
  blocked: "var(--color-red-400)",
  "not set": "var(--color-yellow-400)",
  unassigned: "var(--color-red-400)"
}

export default class extends EditLockController {
  static targets = ["unassign"]
  static values = { verdicts: Object } // by verdict: what the lane says, and the chip ("%{lane}" is the lane's name)

  choose({ params: { tool } }) {
    this.tool = tool
    this.element.dataset.tool = tool
    this.press("tool", tool)
    this.element.querySelectorAll("button[name=to]").forEach((slot) => slot.disabled = tool === "stints")
    if (tool !== "stints") this.element.querySelectorAll("input[name=status]").forEach((input) => input.value = tool)
    this.keepInUrl("tool", tool)
  }

  clock({ params: { clock } }) {
    this.clockChosen = clock
    this.element.dataset.clock = clock
    this.press("clock", clock)
    const local = clock === "local" ? clock : ""
    this.element.querySelectorAll("input[name=clock]").forEach((input) => input.value = local)
    this.keepInUrl("clock", local)
  }

  press(kind, value) {
    this.element.querySelectorAll(`[data-lanes-${kind}-param]`).forEach((button) =>
      button.setAttribute("aria-pressed", button.getAttribute(`data-lanes-${kind}-param`) === value))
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

  // Set Availability: colour from the pressed half-hour to the one under the pointer, then one save on release.
  start(event) {
    const slot = event.target.closest("button[name=to]")
    if (!slot || slot.disabled || event.button !== 0 || this.edit || this.lockedOut) return
    const slots = [ ...slot.form.querySelectorAll("button[name=to]") ]
    this.edit = { form: slot.form, slots, was: slots.map((it) => it.dataset.status), first: slot, last: slot, status: this.element.dataset.tool }
    this.draw()
    this.edit.locking = this.takeLock()
  }

  takeLock() {
    this.keepAlive = setInterval(() => request(this.lockValue, { method: "PATCH" }), 3000) // while the pointer is held
    return super.takeLock()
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

  async end() {
    const edit = this.edit
    if (!edit || edit.saving) return
    edit.saving = true
    clearInterval(this.keepAlive)
    const body = new FormData(edit.form)
    body.set("from", edit.first.value)
    body.set("to", edit.last.value)
    body.set("status", edit.status)
    await this.save({ locking: edit.locking, url: edit.form.action, method: "POST", body,
      undo: () => edit.slots.forEach((slot, i) => this.colour(slot, edit.was[i])) })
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

  // Our own pointer drag, not HTML drag and drop, so it works the same in every browser. Under DRAG_PX it's a click.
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
    Object.assign(drag.block.style, { transform: `translate(${dx}px, ${dy}px)`, zIndex: 50, opacity: 0.85, boxShadow: "0 6px 16px color-mix(in srgb, var(--color-black) 67%, transparent)" })
    const lane = this.laneAt(event.clientY)
    if (lane === drag.lane) return
    this.unlight(drag.lane)
    drag.lane = lane
    this.label(lane)
  }

  laneAt(y) {
    return [ ...this.element.querySelectorAll("[data-lane]") ].find((lane) => {
      const { top, bottom } = lane.getBoundingClientRect()
      return y >= top && y < bottom
    })
  }

  // The lane lights up in the verdict's colour and says it; a chip above the block names the lane and verdict.
  label(lane) {
    const { block } = this.drag
    const status = lane && (lane.dataset.driver ? JSON.parse(block.dataset.verdicts)[lane.dataset.driver] : "unassigned")
    const colour = VERDICT_COLOURS[status]
    const [ verdict, chip ] = this.verdictsValue[status] || []
    let text = ""
    if (lane) {
      text = chip.replace("%{lane}", lane.dataset.lane)
      lane.dataset.drop = status
      lane.style.setProperty("--verdict", colour)
      lane.querySelector("[data-verdict]").textContent = verdict
    }
    Object.assign(block.style, { outline: colour ? `3px solid ${colour}` : "", outlineOffset: "2px" })
    if (!this.dragLabel) {
      this.dragLabel = Object.assign(document.createElement("p"), { className: "fixed z-50 -translate-y-full whitespace-nowrap rounded-md px-2 py-1 text-[13px] font-semibold text-page pointer-events-none" })
      this.dragLabel.dataset.dragLabel = ""
    }
    this.dragLabel.textContent = text
    this.dragLabel.hidden = !lane
    const { left, top } = block.getBoundingClientRect()
    Object.assign(this.dragLabel.style, { left: `${left}px`, top: `${top - 8}px`, backgroundColor: colour })
    this.element.append(this.dragLabel)
  }

  async drop() {
    const drag = this.drag
    if (!drag || drag.saving) return
    clearInterval(this.keepAlive)
    this.unlight(drag.lane)
    this.dragLabel?.remove()
    Object.assign(drag.block.style, { transform: "", zIndex: "", opacity: "", boxShadow: "", outline: "", outlineOffset: "" })
    const lane = drag.moving ? drag.lane : null
    const track = lane?.querySelector("[data-track]")
    if (!track || track === drag.home) {
      if (drag.locking) drag.locking.then(() => request(this.lockValue, { method: "DELETE" }))
      this.drag = null
      return
    }
    drag.saving = true
    this.place(drag.block, track, lane.dataset.colour)
    const body = new FormData()
    body.set("stint[driver]", lane.dataset.driver)
    body.set("lanes", 1)
    const response = await this.save({ locking: drag.locking, url: drag.block.dataset.url, method: "PATCH", body,
      undo: () => this.place(drag.block, drag.home, drag.colour) })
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
    lane.removeAttribute("data-drop")
    lane.style.removeProperty("--verdict")
    lane.querySelector("[data-verdict]").textContent = ""
  }
}

