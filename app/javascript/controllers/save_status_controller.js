import { Controller } from "@hotwired/stimulus"

// The header's save status, over every form on the page: "Saving…" while any save is in flight,
// "N changes not saved" while any was refused (until that same change saves), else "All changes saved".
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
    if (detail.success === false) this.failed.add(change)
    if (detail.success) this.failed.delete(change)
    this.render()
  }

  render() {
    const failed = this.failed.size
    let text, colour
    if (failed) {
      [ text, colour ] = [ `${failed} ${failed === 1 ? "change" : "changes"} not saved`, "text-red-400" ]
    } else if (this.pending) {
      [ text, colour ] = [ "Saving…", "text-zinc-400" ]
    } else {
      [ text, colour ] = [ "All changes saved", "text-green-400" ]
    }
    this.element.textContent = text
    this.element.classList.remove("text-red-400", "text-zinc-400", "text-green-400")
    this.element.classList.add(colour)
  }
}
