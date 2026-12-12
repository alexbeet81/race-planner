import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { request } from "controllers/lanes_controller"
import { presenceId } from "controllers/presence_controller"

// Availability Lanes on a phone: a tap colours at once and saves after. With "Fill a range" on, the first tap
// waits for the second, then the range saves once.
export default class extends Controller {
  static targets = [ "range", "hint" ]
  static values = { colours: Object, lock: String, holder: String } // slot classes by status ("clear" is not set); the lock's URL and holder

  async tap(event) {
    event.preventDefault()
    if (this.lockedOut) return
    const last = event.submitter
    if (this.rangeTarget.checked && !this.first) {
      this.first = last
      last.classList.add("ring-2", "ring-inset", "ring-sky-400")
      this.hintTarget.textContent = "Now tap the last half-hour"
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
    edit.forEach((slot) => this.colour(slot, body.get("status")))

    this.dispatch("saving", { prefix: "lanes" })
    let response = await request(this.lockValue, { method: "POST" })
    if (response.ok) response = await request(this.element.action, { method: "POST", body, headers: { Accept: "application/json" } })
    const { ok } = response
    if (!ok) edit.forEach((slot, i) => this.colour(slot, was[i]))
    this.dispatch("saved", { prefix: "lanes", detail: { ok, conflict: response.status === 409 } })
    if (ok) Turbo.visit(location.href, { action: "replace" }) // morphs, like a live refresh
  }

  lock({ detail: { locked, unlocked } }) {
    if (locked) this.holderValue = locked
    else if (unlocked === this.holderValue) this.holderValue = ""
  }

  morphed() { // a morph drops data-locked, and a page loaded for an earlier URL puts back that URL's status
    this.holderValueChanged()
    this.remember({ target: this.element.querySelector("input[name=status]:checked") })
  }

  holderValueChanged() {
    this.element.toggleAttribute("data-locked", this.lockedOut)
  }

  get lockedOut() {
    return Boolean(this.holderValue) && this.holderValue !== presenceId
  }

  colour(slot, status) {
    const name = status === "clear" ? "Not set" : status[0].toUpperCase() + status.slice(1)
    const badge = slot.querySelector("[data-badge]")
    badge.classList.remove(...Object.values(this.coloursValue).flatMap((classes) => classes.split(" ")))
    badge.classList.add(...this.coloursValue[status].split(" "))
    badge.textContent = name
    slot.dataset.status = status
    const label = slot.getAttribute("aria-label").replace(/: [^,]*/, `: ${name}`)
    slot.setAttribute("aria-label", label)
    slot.title = label
  }

  // The status stays in the URL, so the morph after a save (or a reload) keeps it.
  remember({ target: { value } }) {
    const url = new URL(location.href)
    url.searchParams.set("status", value)
    history.replaceState(history.state, "", url)
  }

  reset() {
    this.first?.classList.remove("ring-2", "ring-inset", "ring-sky-400")
    this.first = null
    this.hintTarget.textContent = ""
  }
}
