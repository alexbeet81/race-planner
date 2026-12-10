import { Controller } from "@hotwired/stimulus"

// The planning grid's keyboard: arrow keys move focus between editable cells (Tab already does, in order).
// Left and right are left to text fields; up and down always move (so they never change a select by accident).
// Bound on the grid element only, so keys outside it are untouched.
const MOVES = { ArrowUp: [ -1, 0 ], ArrowDown: [ 1, 0 ], ArrowLeft: [ 0, -1 ], ArrowRight: [ 0, 1 ] }

export default class extends Controller {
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
