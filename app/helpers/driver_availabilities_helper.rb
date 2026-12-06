module DriverAvailabilitiesHelper
  # Slot and legend colours by status; nil is unassigned (no entry).
  SLOT_COLOURS = {
    nil         => "bg-zinc-800 border-zinc-700 hover:border-zinc-500 text-zinc-500",
    "open"      => "bg-green-500/25 border-green-500/50 hover:border-green-400 text-green-200",
    "tentative" => "bg-amber-400/25 border-amber-400/50 hover:border-amber-300 text-amber-200",
    "blocked"   => "bg-red-500/25 border-red-500/50 hover:border-red-400 text-red-200"
  }.freeze

  def slot_colours(status) = SLOT_COLOURS.fetch(status)
end
