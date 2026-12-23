import { Controller } from "@hotwired/stimulus"
import { cable } from "@hotwired/turbo-rails"

// One id per tab, sent as X-Presence-Id so our own changes don't flash here; it also holds the edit lock,
// whose takes and releases are passed on as presence:lock.
export const presenceId = Math.random().toString(36).slice(2)
const FLASH_MS = 5000

export default class extends Controller {
  static values = { race: String, doing: String, driver: String, key: String }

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
    this.rejoin()
  }

  // The Race Password changed: a new stream, without whoever it locked out.
  keyValueChanged(_, previous) {
    if (previous === undefined || !this.people) return
    this.people.clear()
    this.rejoin()
  }

  rejoin() {
    this.unsubscribe()
    this.subscribe()
  }

  async subscribe() {
    const attempt = this.attempt = {}
    const subscription = await cable.subscribeTo(
      { channel: "PresenceChannel", race: this.raceValue, id: presenceId, doing: this.doingValue, driver: this.driverValue, key: this.keyValue },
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
      const colour = person.colour || "var(--color-no-driver)"
      avatar.className = "inline-grid place-items-center size-[26px] sm:size-7 rounded-full font-semibold text-xs sm:text-[13px] text-page max-sm:ring-2 max-sm:ring-zinc-900"
      avatar.style.backgroundColor = colour
      if (person.id === presenceId) avatar.style.boxShadow = `0 0 0 2px var(--color-panel), 0 0 0 4px ${colour}`
      avatar.textContent = person.driver ? person.name.slice(0, 1) : "?"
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
      row.classList.toggle("changed-remote", live)
      let status = row.querySelector("[data-changed-by]")
      if (live && !status) {
        const slot = row.querySelector("[data-changed-slot]") // the grid's Status cell; the phone list has none
        status = document.createElement("span")
        status.dataset.changedBy = ""
        status.setAttribute("role", "status")
        status.className = slot ? "inline-block rounded-full border border-sky-400 px-2.5 py-px text-xs text-sky-300"
          : "block col-span-full font-body text-xs text-sky-400"
        ;(slot || row).append(status)
      }
      if (live) status.textContent = `${by} changed this`
      else status?.remove()
    }
  }
}
