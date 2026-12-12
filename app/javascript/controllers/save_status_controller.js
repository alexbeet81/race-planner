import { Controller } from "@hotwired/stimulus"

const SAVED_MS = 3000

// The header's save status, over every form on the page: "Saving…" while any save is in flight,
// "N changes not saved" while any was refused (until that same change saves), else "All changes saved".
// Availability Lanes saves (lanes:saving / lanes:saved) show "Saved" for a moment, or "Your change wasn't saved"
// ("Someone else is editing" when the edit lock refused it, a form's 409 too) until the next one saves.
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
    const conflict = detail.fetchResponse?.statusCode === 409 // the edit lock: said as Someone else is editing instead
    if (detail.success === false && !conflict) this.failed.add(change)
    if (detail.success) this.failed.delete(change)
    if (detail.success !== undefined) this.lanesFailed = conflict && "Someone else is editing"
    this.render()
  }

  saving() {
    this.pending++
    this.render()
  }

  saved({ detail: { ok, conflict } }) {
    this.pending = Math.max(0, this.pending - 1)
    this.lanesFailed = !ok && (conflict ? "Someone else is editing" : "Your change wasn't saved")
    this.justSaved = ok
    clearTimeout(this.timer)
    if (ok) this.timer = setTimeout(() => { this.justSaved = false; this.render() }, SAVED_MS)
    this.render()
  }

  render() {
    const failed = this.failed.size
    let text, colour
    if (this.lanesFailed && !this.pending) {
      [ text, colour ] = [ this.lanesFailed, "text-red-400" ]
    } else if (failed) {
      [ text, colour ] = [ `${failed} ${failed === 1 ? "change" : "changes"} not saved`, "text-red-400" ]
    } else if (this.pending) {
      [ text, colour ] = [ "Saving…", "text-zinc-400" ]
    } else if (this.justSaved) {
      [ text, colour ] = [ "Saved", "text-green-400" ]
    } else {
      [ text, colour ] = [ "All changes saved", "text-green-400" ]
    }
    this.element.textContent = text
    this.element.classList.remove("text-red-400", "text-zinc-400", "text-green-400")
    this.element.classList.add(colour)
  }
}
