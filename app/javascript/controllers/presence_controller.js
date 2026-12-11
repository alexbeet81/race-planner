import { Controller } from "@hotwired/stimulus"
import { cable } from "@hotwired/turbo-rails"

// Presence (PresenceChannel): avatars of who has this Race open, and a flash on a Stint row a teammate just changed.
// One id per browser tab, sent with every Turbo request (X-Presence-Id) so our own changes don't flash here. It also
// holds the edit lock (EditLock), whose takes and releases are passed on as presence:lock for the lanes.
export const presenceId = Math.random().toString(36).slice(2)
const FLASH_MS = 5000

export default class extends Controller {
  static values = { race: String, doing: String, driver: String }

  connect() {
    this.people = new Map()
    this.flashes = new Map() // row id => { by, until }
    this.sendId = (event) => { event.detail.fetchOptions.headers["X-Presence-Id"] = presenceId }
    this.reflash = () => this.showFlashes()
    document.addEventListener("turbo:before-fetch-request", this.sendId)
    document.addEventListener("turbo:morph", this.reflash)
    this.subscribe()
  }

  disconnect() {
    document.removeEventListener("turbo:before-fetch-request", this.sendId)
    document.removeEventListener("turbo:morph", this.reflash)
    this.unsubscribe()
  }

  // Who are you changed (the morph updates this value): join again as the new Driver.
  driverValueChanged(_, previous) {
    if (previous === undefined || !this.people) return
    this.unsubscribe()
    this.subscribe()
  }

  async subscribe() {
    const attempt = this.attempt = {}
    const subscription = await cable.subscribeTo(
      { channel: "PresenceChannel", race: this.raceValue, id: presenceId, doing: this.doingValue, driver: this.driverValue },
      { received: (message) => this.received(message) }
    )
    if (this.attempt === attempt) this.subscription = subscription
    else subscription.unsubscribe() // superseded or disconnected while subscribing
  }

  unsubscribe() {
    this.attempt = null
    this.subscription?.unsubscribe()
    this.subscription = null
  }

  // The live refresh would morph our avatars away; the element's own attributes (Who are you) still update.
  keep(event) {
    if (event.target !== this.element) event.preventDefault()
  }

  received({ joined, here, left, changed, by, from, locked, unlocked }) {
    if (locked || unlocked) this.dispatch("lock", { target: document, detail: { locked, unlocked } })
    const person = joined || here
    if (person) {
      this.people.set(person.id, person)
      if (joined && joined.id !== presenceId) this.subscription?.perform("here")
    }
    if (left) this.people.delete(left)
    if (person || left) this.render()
    if (changed && from !== presenceId) {
      for (const row of [ changed, `phone_${changed}` ]) this.flashes.set(row, { by, until: Date.now() + FLASH_MS })
      this.showFlashes()
      setTimeout(() => this.showFlashes(), FLASH_MS)
    }
  }

  render() {
    this.element.replaceChildren(...[ ...this.people.values() ].map((person) => {
      const avatar = document.createElement("span")
      const label = `${person.name}${person.id === presenceId ? " (you)" : ""}`
      avatar.title = person.doing ? `${label}: on ${person.doing}` : label
      avatar.setAttribute("role", "img")
      avatar.setAttribute("aria-label", label)
      avatar.className = "inline-flex items-center justify-center w-7 h-7 rounded-full border-2 border-zinc-900 font-display font-bold text-xs text-zinc-950"
      avatar.style.backgroundColor = person.colour || "#52525b"
      avatar.textContent = person.driver_id ? person.name.slice(0, 2) : "?"
      return avatar
    }))
  }

  // Each live refresh morphs the rows back to the server's HTML, so the flash is put back until it runs out.
  showFlashes() {
    for (const [ id, { by, until } ] of this.flashes) {
      const row = document.getElementById(id)
      const live = Date.now() < until
      if (!live) this.flashes.delete(id)
      if (!row) continue
      row.classList.toggle("outline-2", live)
      row.classList.toggle("outline-sky-400", live)
      let status = row.querySelector(":scope > [data-changed-by]")
      if (live && !status) {
        status = document.createElement("span")
        status.dataset.changedBy = ""
        status.setAttribute("role", "status")
        status.className = "block col-span-full font-body text-xs text-sky-400" // a row of its own in the grid
        row.append(status)
      }
      if (live) status.textContent = `${by} changed this`
      else status?.remove()
    }
  }
}
