import { Controller } from "@hotwired/stimulus"

// Shows a <time datetime> in the reader's own time zone, e.g. "Sat 14:00 your time".
export default class extends Controller {
  connect() {
    const time = new Date(this.element.getAttribute("datetime"))
    this.element.textContent = `${time.toLocaleString([], { weekday: "short", hour: "2-digit", minute: "2-digit" })} your time`
  }
}
