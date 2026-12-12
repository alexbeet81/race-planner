import { Turbo } from "@hotwired/turbo-rails"
import { EditLockController } from "controllers/edit_lock"

// Availability Lanes on a phone: a tap colours at once and saves after. With "Fill a range" on, the first tap
// waits for the second, then the range saves once.
export default class extends EditLockController {
  static targets = [ "range", "hint" ]
  static values = { hints: Object } // tap and tapLast fill in %{status}

  connect() {
    this.showHint()
  }

  async tap(event) {
    event.preventDefault()
    if (this.lockedOut) return
    const last = event.submitter
    if (this.rangeTarget.checked && !this.first) {
      this.first = last
      last.style.border = "2px dashed var(--color-yellow-400)"
      this.showHint()
      return
    }
    const first = this.first || last
    this.reset()

    const slots = [ ...this.element.querySelectorAll("button[name=to]") ]
    const [ from, to ] = [ slots.indexOf(first), slots.indexOf(last) ].sort((a, b) => a - b)
    const edit = slots.slice(from, to + 1)
    const was = edit.map((slot) => slot.dataset.status)
    const body = new FormData(this.element)
    body.set("from", first.value)
    body.set("to", last.value)
    edit.forEach((slot) => this.showStatus(slot, body.get("status")))

    const { ok } = await this.save({ locking: this.takeLock(), url: this.element.action, method: "POST", body,
      undo: () => edit.forEach((slot, i) => this.showStatus(slot, was[i])) })
    if (ok) Turbo.visit(location.href, { action: "replace" }) // morphs, like a live refresh
  }

  morphed() { // a morph drops data-locked, and a page loaded for an earlier URL puts back that URL's status
    this.holderValueChanged()
    this.remember({ target: this.element.querySelector("input[name=status]:checked") })
  }

  showStatus(slot, status) {
    slot.querySelector("[data-badge]").textContent = this.colour(slot, status)
  }

  // The status stays in the URL, so the morph after a save (or a reload) keeps it.
  remember({ target: { value } }) {
    this.keepInUrl("status", value)
    this.showHint()
  }

  showHint() {
    const name = this.element.querySelector("input[name=status]:checked").closest("label").textContent.trim()
    const { tap, tapLast, tapFirst } = this.hintsValue
    this.hintTarget.toggleAttribute("data-waiting", Boolean(this.first))
    if (!this.rangeTarget.checked) this.hintTarget.textContent = tap.replace("%{status}", name)
    else if (this.first) this.hintTarget.textContent = tapLast.replace("%{status}", name)
    else this.hintTarget.textContent = tapFirst
  }

  reset() {
    this.first?.style.removeProperty("border")
    this.first = null
    this.showHint()
  }
}
