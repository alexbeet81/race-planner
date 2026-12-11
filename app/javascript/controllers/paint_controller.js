import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { request } from "controllers/lanes_controller"

// Availability on a phone: a tapped half-hour colours at once and saves in the background (`to`). With "Fill a range"
// on, the first tap is held back, and the second colours the whole range and saves it once (`from`, `to`).
// A failed save puts the colours back; a good one morphs the page so Team Availability catches up.
export default class extends Controller {
  static targets = [ "range", "hint" ]
  static values = { colours: Object } // slot classes by status ("clear" is not set)

  async tap(event) {
    event.preventDefault()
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
    const { ok } = await request(this.element.action, { method: "POST", body, headers: { Accept: "application/json" } })
    if (!ok) edit.forEach((slot, i) => this.colour(slot, was[i]))
    this.dispatch("saved", { prefix: "lanes", detail: { ok } })
    if (ok) Turbo.visit(location.href, { action: "replace" }) // morphs, like a live refresh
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

  // The paint status stays in the URL, so the morph after a save (or a reload) keeps it.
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
