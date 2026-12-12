import { Controller } from "@hotwired/stimulus"

// Race day on the Schedule. Its clock starts from the server's time at render, so every teammate's screen agrees,
// and ticks on in the browser. "Car rejoined" freezes that clock at the tap; Confirm sends the frozen time.
export default class extends Controller {
  static targets = [ "clock", "countdown", "laps", "typed", "confirm", "frozenTime", "confirmLaps", "confirmInLap", "actualEnd", "inLap" ]
  static values = { now: String, greenFlag: String, start: String, inLapBase: Number }

  connect() {
    this.timer = setInterval(() => this.tick(), 1000)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  // A refresh renders a new server time.
  nowValueChanged() {
    this.renderedAt = performance.now()
  }

  now() {
    return new Date(Date.parse(this.nowValue) + performance.now() - this.renderedAt)
  }

  tick() {
    const now = this.now()
    this.clockTargets.forEach((clock) => clock.textContent = hms(now))
    if (!this.hasCountdownTarget) return

    const left = Date.parse(this.greenFlagValue) - now
    if (left <= 0) {
      clearInterval(this.timer)
      window.Turbo.visit(location.href, { action: "replace" }) // the race is running: show On track
    } else {
      this.countdownTarget.textContent = hms(new Date(left))
    }
  }

  fewer() {
    this.lapsTarget.stepDown()
    this.showLaps()
  }

  more() {
    this.lapsTarget.stepUp()
    this.showLaps()
  }

  // The confirmation's stepper changes the same Actual Laps.
  showLaps() {
    this.confirmLapsTarget.textContent = this.lapsTarget.value
    this.confirmInLapTarget.textContent = this.inLap()
  }

  freeze() {
    const typed = this.typedTarget.value.trim()
    if (typed && !this.typedTarget.reportValidity()) return
    if (!this.lapsTarget.reportValidity()) return

    this.frozen = typed ? this.typedAt(typed) : this.now()
    this.frozenTimeTarget.textContent = hms(this.frozen)
    this.showLaps()
    this.confirmTarget.showModal()
  }

  // Runs before the Confirm button submits the form.
  confirm() {
    this.actualEndTarget.value = this.frozen.toISOString()
    this.inLapTarget.value = this.inLap()
    this.confirmTarget.close()
  }

  cancel() {
    this.confirmTarget.close()
  }

  // A teammate's refresh renders the confirmation closed; keep it as this user left it.
  keepOpen(event) {
    if (event.detail.attributeName === "open") event.preventDefault()
  }

  inLap() {
    return this.inLapBaseValue + Number(this.lapsTarget.value)
  }

  // A typed UTC hh:mm:ss: its first moment at or after the Stint's start.
  typedAt(typed) {
    const start = new Date(this.startValue)
    const at = new Date(start)
    at.setUTCHours(...typed.split(":").map(Number), 0)
    if (at < start) at.setUTCDate(at.getUTCDate() + 1)
    return at
  }
}

function hms(date) {
  return date.toISOString().slice(11, 19)
}
