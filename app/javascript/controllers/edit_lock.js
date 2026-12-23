import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { presenceId } from "controllers/presence_controller"
import { STREAM, pageHeader } from "controllers/availability_parts_controller"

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

// Drawn before it's saved, so its part is no longer the version the server sent: the next answer must hold it.
export function outdated(element) {
  element.closest("[data-part]").dataset.part = ""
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
  // Resolves to the answer's HTML (the page's changed parts, for finishEdit): "" if it got lost, null if it wasn't saved.
  async save({ locking, url, method, body, stint, undo }) {
    this.dispatch("saving", { prefix: "lanes" })
    let response = await locking
    if (response.ok) response = await request(url, { method, body, headers: { Accept: STREAM, ...pageHeader(stint) } })
    if (!response.ok) undo()
    const reason = response.status === 422 ? await response.text() : undefined // a validation refusal says why
    this.dispatch("saved", { prefix: "lanes", detail: { ok: response.ok, conflict: response.status === 409, reason } })
    return response.ok ? response.text().catch(() => "") : null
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
    outdated(slot)
    return name
  }

  // Through Turbo's own history: it compares a redirect with the address it knows, and only morphs when they match.
  keepInUrl(key, value) {
    const url = new URL(location.href)
    value ? url.searchParams.set(key, value) : url.searchParams.delete(key)
    if (url.href === location.href) return // browsers limit how often it can change
    const { history } = Turbo.session
    history.replace(url, history.restorationIdentifier)
  }
}
