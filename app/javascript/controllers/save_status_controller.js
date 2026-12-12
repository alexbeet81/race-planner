import { Controller } from "@hotwired/stimulus"
import { REFUSAL } from "controllers/edit_lock"

const SAVED_MS = 3000
// Desktop shows a coloured pill; a phone shows coloured text.
const RED = "sm:bg-red-600 text-[#f87171]"
const GREY = "sm:bg-zinc-700 text-zinc-400"
const GREEN = "sm:bg-green-600 text-[#86efac]"

// A refused form change stays "not saved" until that same change saves. A refused lanes edit (lanes:saved) shows
// until the next save; a 409 says "Someone else is editing" instead.
export default class extends Controller {
  connect() {
    this.pending = 0
    this.failed = new Set()
    this.changes = new WeakMap() // form → the change it's sending (submit-end doesn't carry the form data)
  }

  start({ target, detail }) {
    this.changes.set(target, `${target.action} ${[ ...detail.formSubmission.body.keys() ].sort()}`)
    this.pending++
    this.render()
  }

  // A cancelled submission (superseded) has no `success` at all: it's neither saved nor refused.
  end({ target, detail }) {
    this.pending = Math.max(0, this.pending - 1)
    const change = this.changes.get(target)
    const conflict = detail.fetchResponse?.statusCode === 409 // the edit lock: said as REFUSAL instead
    if (detail.success === false && !conflict) this.failed.add(change)
    if (detail.success) this.failed.delete(change)
    if (detail.success !== undefined) this.refusal = conflict && REFUSAL
    this.render()
  }

  saving() {
    this.pending++
    this.render()
  }

  saved({ detail: { ok, conflict } }) {
    this.pending = Math.max(0, this.pending - 1)
    this.refusal = !ok && (conflict ? REFUSAL : "Your change wasn't saved")
    this.justSaved = ok
    clearTimeout(this.timer)
    if (ok) this.timer = setTimeout(() => { this.justSaved = false; this.render() }, SAVED_MS)
    this.render()
  }

  render() {
    const failed = this.failed.size
    let text, colour
    if (this.refusal && !this.pending) {
      [ text, colour ] = [ this.refusal, RED ]
    } else if (failed) {
      [ text, colour ] = [ `${failed} ${failed === 1 ? "change" : "changes"} not saved`, RED ]
    } else if (this.pending) {
      [ text, colour ] = [ "Saving…", GREY ]
    } else if (this.justSaved) {
      [ text, colour ] = [ "Saved", GREEN ]
    } else {
      [ text, colour ] = [ "All changes saved", GREEN ]
    }
    this.element.textContent = text
    this.element.classList.remove(...`${RED} ${GREY} ${GREEN}`.split(" "))
    this.element.classList.add(...colour.split(" "))
  }
}
