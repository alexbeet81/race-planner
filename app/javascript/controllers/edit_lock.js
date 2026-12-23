import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { presenceId } from "controllers/presence_controller"

// Never throws: a network failure is status 0, never mistaken for a lock conflict (409). Turbo's fetch tags the
// request so this tab ignores the live refresh its own save causes.
export async function request(url, { headers, ...options }) {
  const csrf = document.querySelector("meta[name=csrf-token]")?.content
  try {
    return await Turbo.fetch(url, { ...options, headers: { ...headers, "X-Presence-Id": presenceId, "X-CSRF-Token": csrf } })
  } catch {
    return { ok: false, status: 0 }
  }
}

// Shared by the desktop (lanes) and phone (phone-lanes) controllers: the edit lock (ADR 0003), saving and slot colours.
export class EditLockController extends Controller {
  // Slot classes and names by status; the lock's URL and holder
  static values = { colours: Object, statuses: Object, lock: String, holder: String }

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

  takeLock() {
    return request(this.lockValue, { method: "POST" })
  }

  // Waits for the lock, then saves; `undo` runs if either fails. The header's save status hears lanes:saving/saved.
  async save({ locking, url, method, body, undo }) {
    this.dispatch("saving", { prefix: "lanes" })
    let response = await locking
    if (response.ok) response = await request(url, { method, body, headers: { Accept: "application/json" } })
    if (!response.ok) undo()
    const reason = response.status === 422 ? await response.text() : undefined // a validation refusal says why
    this.dispatch("saved", { prefix: "lanes", detail: { ok: response.ok, conflict: response.status === 409, reason } })
    return response
  }

  classes(status) {
    return this.coloursValue[status].split(" ")
  }

  // Colours `badge` (the slot itself on desktop) and puts the status in the slot's label, after its first ": ".
  colour(slot, status, badge = slot) {
    const name = this.statusesValue[status]
    badge.classList.remove(...Object.keys(this.coloursValue).flatMap((key) => this.classes(key)))
    badge.classList.add(...this.classes(status))
    slot.dataset.status = status
    const label = slot.getAttribute("aria-label").replace(/: [^,]*/, `: ${name}`)
    slot.setAttribute("aria-label", label)
    slot.title = label
    return name
  }

  // Through Turbo's own history: it compares a redirect with the address it knows, and only morphs when they match.
  keepInUrl(key, value) {
    const url = new URL(location.href)
    value ? url.searchParams.set(key, value) : url.searchParams.delete(key)
    const { history } = Turbo.session
    history.replace(url, history.restorationIdentifier)
  }
}
