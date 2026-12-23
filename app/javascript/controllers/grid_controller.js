import { Controller } from "@hotwired/stimulus"

// Arrow keys move between editable cells. Left and right are left to text fields; up and down always
// move, so they never change a select by accident.
const MOVES = { ArrowUp: [ -1, 0 ], ArrowDown: [ 1, 0 ], ArrowLeft: [ 0, -1 ], ArrowRight: [ 0, 1 ] }

export default class extends Controller {
  static targets = [ "headings", "rows" ]

  // On <html>, where a live refresh's morph leaves it alone. Rounded down so no gap shows under the tabs.
  connect() {
    const tabs = document.getElementById("race_tabs")
    this.tabsObserver = new ResizeObserver(() => {
      document.documentElement.style.setProperty("--tabs-height", `${Math.floor(tabs.getBoundingClientRect().height)}px`)
    })
    this.tabsObserver.observe(tabs)
  }

  disconnect() {
    this.tabsObserver.disconnect()
  }

  // The headings are outside the sideways scroller (inside it they couldn't pin to the page), so they copy its position.
  follow() {
    this.headingsTarget.scrollLeft = this.rowsTarget.scrollLeft
  }

  move(event) {
    const step = MOVES[event.key]
    const field = event.target
    if (!step || event.altKey || event.ctrlKey || event.metaKey) return
    if (step[1] && field instanceof HTMLInputElement && field.type !== "checkbox") return

    const rows = [ ...this.element.querySelectorAll("[data-grid-row]") ]
    const row = rows.findIndex((r) => r.contains(field))
    if (row < 0) return
    const column = cells(rows[row]).indexOf(field)
    const targetRow = rows[row + step[0]]
    const target = targetRow && cells(targetRow)[column + step[1]]
    event.preventDefault()
    target?.focus()
  }
}

function cells(row) {
  return [ ...row.querySelectorAll("select, input:not([type=hidden]), button") ].filter((el) => !el.disabled)
}
