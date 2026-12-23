import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Keeps the Availability page right without loading it: a save's answer, or for a teammate's change one fetch, holds
// only the parts that changed (AvailabilityParts). Neither is drawn while another edit is under way.
export const STREAM = "text/vnd.turbo-stream.html"
let page // the one connected

// An edit is a drag, a tap or a form being sent, from its start until its save is answered.
export const beginEdit = () => page.begin()
export const finishEdit = (edit, html) => page.finish(edit, html)

// What this page shows, for the server to compare. `stint` is the one whose side panel to send.
export function pageHeader(stint = document.querySelector("[data-stint][data-selected]")?.dataset.stint) {
  const choices = Object.fromEntries(new URLSearchParams(location.search))
  const parts = Object.fromEntries([ ...document.querySelectorAll("[data-part]") ].map((part) => [ part.id, part.dataset.part ]))
  const json = JSON.stringify({ choices, stint, parts })
  // A header can't hold every character a URL can
  return { "X-Availability-Page": json.replace(/[^\x20-\x7e]/g, (c) => `\\u${c.charCodeAt(0).toString(16).padStart(4, "0")}`) }
}

// The last stream of every answer (parts.turbo_stream.erb).
Turbo.StreamActions.parts_rendered = () => document.documentElement.dispatchEvent(new CustomEvent("parts:rendered", { bubbles: true }))

export default class extends Controller {
  connect() {
    page = this
    this.underWay = new Set()
    this.forms = new WeakMap() // form submission → its edit
    this.stale = this.fetching = false
  }

  disconnect() {
    this.underWay.clear() // a late answer mustn't draw on the next page
  }

  begin() {
    this.latest = {}
    this.underWay.add(this.latest)
    return this.latest
  }

  // `html` is the save's answer (null if it wasn't saved). Another edit started since, or still under way, may not be in it.
  finish(edit, html = null) {
    if (!this.underWay.delete(edit)) return
    if (html && edit === this.latest && !this.underWay.size) {
      Turbo.renderStreamMessage(html)
    } else if (html !== null) {
      this.stale = true
      Turbo.renderStreamMessage(undoOnly(html))
    }
    this.catchUp()
  }

  // The Race's live refresh, which Turbo would answer by loading the page. Our own saves cause one too: ignored.
  signal(event) {
    const stream = event.target
    if (stream.getAttribute("action") !== "refresh") return
    event.preventDefault()
    if (Turbo.session.recentRequests.has(stream.requestId)) return
    this.stale = true
    this.catchUp()
  }

  async catchUp() {
    if (!this.stale || this.underWay.size || this.fetching) return
    this.stale = false
    this.fetching = true
    const { latest } = this
    const html = await this.fetchParts()
    this.fetching = false
    if (!this.element.isConnected) return
    if (this.underWay.size || this.latest !== latest) this.stale = true // an edit since: this answer is from before it
    else if (html) Turbo.renderStreamMessage(html)
    else return Turbo.visit(location.href, { action: "replace" }) // the Race is gone, or locked: the page says so
    this.catchUp()
  }

  async fetchParts() {
    const url = new URL(location.href)
    url.searchParams.set("parts", 1)
    try {
      const response = await Turbo.fetch(url.href, { headers: { Accept: STREAM, ...pageHeader() } })
      return response.ok && isStream(response.headers.get("Content-Type")) && await response.text()
    } catch {
      return null
    }
  }

  // Forms Turbo sends (the side panel, Unassign all Stints, Undo) are edits like the others.
  submitStart({ detail: { formSubmission } }) {
    this.forms.set(formSubmission, this.begin())
  }

  tag({ detail: { fetchOptions } }) {
    if (fetchOptions.method.toUpperCase() !== "GET") Object.assign(fetchOptions.headers, pageHeader())
  }

  // Keeps the answer from Turbo, which would draw it even in the middle of another edit.
  answered(event) {
    if (!isStream(event.detail.fetchResponse.contentType)) return
    event.preventDefault()
    event.stopPropagation()
  }

  async submitEnd({ detail: { formSubmission, success, fetchResponse } }) {
    const html = success && isStream(fetchResponse.contentType) ? await fetchResponse.responseText.catch(() => "") : null
    this.finish(this.forms.get(formSubmission), html)
  }

  // The server renders the dialogs and the header's Copy and Delete closed; one being filled in stays open.
  keepOpen(event) {
    if (event.detail.attributeName === "open") event.preventDefault()
  }
}

function isStream(contentType) {
  return Boolean(contentType?.startsWith(STREAM))
}

function undoOnly(html) {
  const template = document.createElement("template")
  template.innerHTML = html
  template.content.querySelectorAll("turbo-stream:not([target=undo])").forEach((stream) => stream.remove())
  return template.innerHTML
}
