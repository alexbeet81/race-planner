import { Turbo } from "@hotwired/turbo-rails"
import { EditLockController, request } from "controllers/edit_lock"
import { savesSettled } from "controllers/autosave_controller"

// Availability Lanes on desktop: Set Availability by dragging along a lane, or in Edit Stints, Assign by dragging a Stint.
// Each edit draws at once, takes the edit lock (ADR 0003) and saves on let go; a failed save is undone.
const DRAG_PX = 5
// The colour of the lane under a dragged Stint, by verdict. What it says comes from the verdicts value.
const VERDICT_COLOURS = {
  open: "var(--color-green-300)",
  tentative: "var(--color-yellow-400)",
  blocked: "var(--color-red-400)",
  "not set": "var(--color-yellow-400)",
  unassigned: "var(--color-red-400)"
}

export default class extends EditLockController {
  static targets = [ "unassign", "switch", "setting", "hours", "stillToFill", "panel" ]
  static values = { verdicts: Object, texts: Object } // verdicts: what a lane says under a dragged Stint

  connect() {
    this.editingStints = this.element.hasAttribute("data-editing-stints")
    this.tool = this.element.dataset.tool
    this.clockChosen = this.element.dataset.clock
  }

  toggleStints() {
    this.editingStints = !this.editingStints
    if (!this.editingStints) this.deselect()
    this.showChoices()
    this.switchTarget.focus() // Done hides itself
    if (this.editingStints && this.behind) this.refresh()
  }

  choose({ params: { tool } }) {
    this.tool = tool
    this.showChoices()
  }

  clock({ params: { clock } }) {
    this.clockChosen = clock
    this.showChoices()
  }

  // Mode, status and clock, on the page and in the URL.
  showChoices() {
    const { editingStints, tool, clockChosen: clock } = this
    this.element.toggleAttribute("data-editing-stints", editingStints)
    this.switchTarget.setAttribute("aria-checked", editingStints)
    this.element.querySelectorAll("button[name=to]").forEach((slot) => slot.disabled = editingStints)
    this.element.dataset.tool = tool
    this.press("tool", tool)
    const name = this.element.querySelector(`[data-lanes-tool-param=${tool}] [data-tool-name]`).textContent
    this.settingTarget.textContent = this.textsValue.setting.replace("%{status}", name)
    this.element.dataset.clock = clock
    this.press("clock", clock)
    this.keepInUrl("edit", editingStints && "stints")
    this.keepInUrl("tool", tool !== "open" && tool)
    this.keepInUrl("clock", clock === "local" && clock)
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

  select({ currentTarget, detail }) {
    if (this.dragged && detail) return // the click that ends a drag; a keyboard's has no detail
    this.open(currentTarget)
  }

  // Outlined at once. The panel waits for its own unsaved changes: replacing it would lose them.
  async open({ dataset: { stint, url } }) {
    this.selected = stint
    this.reselect()
    await savesSettled()
    if (this.selected !== stint) return
    this.panelTarget.replaceChildren()
    this.panelTarget.src = url
  }

  deselect() {
    this.selected = null
    this.panelTarget.removeAttribute("src")
    this.say(this.textsValue.clickAStint)
    this.reselect()
  }

  // The panel's own load failed (its forms' answers also bubble here); clicking the Stint loads it again.
  panelFailed(event) {
    if (event.target !== this.panelTarget || event.detail.fetchResponse?.succeeded) return
    event.preventDefault()
    this.say(this.textsValue.panelFailed)
  }

  say(text) {
    this.panelTarget.replaceChildren(Object.assign(document.createElement("p"), { className: "text-[13px] text-zinc-400", textContent: text }))
  }

  // A Driver button's refusal, said where the panel's autosaving form (which says its own) shows one.
  async assigned({ target, detail: { success, fetchResponse } }) {
    const status = this.panelTarget.querySelector("[data-autosave-target=status]")
    if (!status || target.contains(status)) return
    const reason = success === false && (await fetchResponse?.responseText || this.textsValue.unreachable)
    status.textContent = reason ? this.textsValue.notSaved.replace("%{reason}", () => reason) : ""
    status.dataset.state = reason ? "refused" : ""
  }

  // A page loaded for an earlier URL (a save's catch-up, a live refresh) would undo a choice made since.
  morphed() {
    if (!this.element.querySelector("[data-lanes-clock-param]")) this.clockChosen = "utc" // no You any more, so no Local Time
    this.showChoices()
    if (this.selected && !this.element.querySelector(`[data-stint="${this.selected}"]`)) this.deselect()
    this.reselect()
  }

  reselect() { // a morph drops data-selected and data-locked
    this.holderValueChanged()
    this.element.querySelectorAll("[data-stint]").forEach((stint) => stint.toggleAttribute("data-selected", stint.dataset.stint === this.selected))
  }

  refresh() { // morphed, like the live one
    this.held = this.behind = false
    Turbo.visit(location.href, { action: "replace" })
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
    const { ok } = await this.save({ locking: edit.locking, url: edit.form.action, method: "POST", body,
      undo: () => edit.slots.forEach((slot, i) => this.colour(slot, edit.was[i])) })
    this.edit = null
    if (ok) this.showHoursLeft()
    this.behind ||= ok // the Stints' warnings and verdicts are from before this save
    if (this.held || (this.behind && this.editingStints)) this.refresh()
  }

  showHoursLeft() {
    const { toFill, filled, hoursLeft, everyone } = this.textsValue
    const left = this.hoursTargets.flatMap((label) => {
      const hours = label.closest("[data-lane]").querySelectorAll("[data-status=clear]").length / 2
      label.toggleAttribute("data-filled", !hours)
      label.textContent = hours ? toFill.replace("%{hours}", hours) : filled
      return hours ? [ hoursLeft.replace("%{hours}", hours).replace("%{name}", () => label.dataset.name) ] : []
    })
    this.stillToFillTarget.toggleAttribute("data-filled", !left.length)
    this.stillToFillTarget.textContent = left.join(" · ") || everyone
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
    this.dragged = false
    if (event.button !== 0 || this.drag || this.lockedOut) return
    const block = event.currentTarget
    this.drag = { block, y: event.clientY, home: block.parentElement, colour: block.style.backgroundColor }
    block.setPointerCapture(event.pointerId)
  }

  move(event) {
    const drag = this.drag
    if (!drag || drag.saving) return
    const dy = event.clientY - drag.y // up and down only: a Stint's time never changes
    if (!drag.moving && Math.abs(dy) < DRAG_PX) return
    if (!drag.moving) drag.locking = this.takeLock()
    drag.moving = this.dragged = true
    Object.assign(drag.block.style, { transform: `translateY(${dy}px)`, zIndex: 5, opacity: 0.85 })
    const lane = this.laneAt(event.clientY)
    if (lane === drag.lane) return
    this.unlight(drag.lane)
    drag.lane = lane
    this.light(lane)
  }

  laneAt(y) {
    return [ ...this.element.querySelectorAll("[data-lane]") ].find((lane) => {
      const { top, bottom } = lane.getBoundingClientRect()
      return y >= top && y < bottom
    })
  }

  // The lane lights up in the verdict's colour and says it.
  light(lane) {
    if (!lane) return
    const status = lane.dataset.driver ? JSON.parse(this.drag.block.dataset.verdicts)[lane.dataset.driver] : "unassigned"
    lane.dataset.drop = status
    lane.style.setProperty("--verdict", VERDICT_COLOURS[status])
    lane.querySelector("[data-verdict]").textContent = this.verdictsValue[status]
  }

  async drop() {
    const drag = this.drag
    if (!drag || drag.saving) return
    clearInterval(this.keepAlive)
    this.unlight(drag.lane)
    Object.assign(drag.block.style, { transform: "", zIndex: "", opacity: "" })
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
    if (response.ok && this.editingStints) this.open(drag.block)
    if (response.ok || this.held) this.refresh() // counts, warnings and the Undo toast catch up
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

