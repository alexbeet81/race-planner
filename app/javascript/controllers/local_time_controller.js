import { Controller } from "@hotwired/stimulus"

// Shows a <time datetime> in the reader's own time zone, e.g. "your time Sat 14:00".
export default class extends Controller {
  connect() {
    const time = new Date(this.element.getAttribute("datetime"))
    this.element.textContent = `your time ${time.toLocaleString([], { weekday: "short", hour: "2-digit", minute: "2-digit" })}`
  }
}
