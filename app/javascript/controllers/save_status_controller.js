import { Controller } from "@hotwired/stimulus"

const SAVED_MS = 3000
// Desktop shows a coloured pill; a phone shows coloured text.
const RED = "sm:bg-red-600 text-red-400"
const GREY = "sm:bg-zinc-700 text-zinc-400"
const GREEN = "sm:bg-green-600 text-green-300"

// A refused form change stays "not saved" until that same change saves. A refused lanes edit (lanes:saved) shows
// until the next save; a 409 says the edit lock's refusal instead.
export default class extends Controller {
  static values = { texts: Object } // its wording, from en.yml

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
    const conflict = detail.fetchResponse?.statusCode === 409 // the edit lock: said as its refusal instead
    if (detail.success === false && !conflict) this.failed.add(change)
    if (detail.success) this.failed.delete(change)
    if (detail.success !== undefined) this.refusal = conflict && this.textsValue.refusal
    this.render()
  }

  saving() {
    this.pending++
    this.render()
  }

  saved({ detail: { ok, conflict, reason } }) {
    this.pending = Math.max(0, this.pending - 1)
    const notSaved = reason ? this.textsValue.notSavedReason.replace("%{reason}", () => reason) : this.textsValue.notSaved
    this.refusal = !ok && (conflict ? this.textsValue.refusal : notSaved)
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
      [ text, colour ] = [ failed === 1 ? this.textsValue.changeNotSaved : this.textsValue.changesNotSaved.replace("%{count}", failed), RED ]
    } else if (this.pending) {
      [ text, colour ] = [ this.textsValue.saving, GREY ]
    } else if (this.justSaved) {
      [ text, colour ] = [ this.textsValue.saved, GREEN ]
    } else {
      [ text, colour ] = [ this.textsValue.allSaved, GREEN ]
    }
    this.element.textContent = text
    this.element.classList.remove(...`${RED} ${GREY} ${GREEN}`.split(" "))
    this.element.classList.add(...colour.split(" "))
  }
}
