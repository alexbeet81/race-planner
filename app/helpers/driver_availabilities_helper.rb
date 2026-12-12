module DriverAvailabilitiesHelper
  # Slot and legend colours by status; nil is not set (no entry). Blocked is hatched.
  SLOT_COLOURS = {
    nil         => "bg-zinc-800 border-zinc-700 hover:border-zinc-500 text-zinc-500",
    "open"      => "bg-green-500/25 border-green-500/50 hover:border-green-400 text-green-200",
    "tentative" => "bg-amber-400/25 border-amber-400/50 hover:border-amber-300 text-amber-200",
    "blocked"   => "bg-red-500/25 bg-[image:repeating-linear-gradient(45deg,rgb(239_68_68/0.45)_0_3px,transparent_3px_7px)] border-red-500/50 hover:border-red-400 text-red-200"
  }.freeze

  NOT_SET = [ "clear", "not set" ].freeze # the Clear tool and a Driver's verdict for a Stint

  def slot_colours(status) = SLOT_COLOURS.fetch(status.in?(NOT_SET) ? nil : status)

  def slot_colours_json = SLOT_COLOURS.except(nil).merge(NOT_SET.index_with { SLOT_COLOURS[nil] }).to_json

  # A Stint block's place on a lane, as % of the lane (all its slots); cut at the flag.
  def lane_position(race, planned)
    first = DriverAvailability.slot_start(race.green_flag_at)
    span = DriverAvailability.slots(first, race.chequered_flag_at).size * DriverAvailability::SLOT
    percent = ->(at) { (at - first) / span * 100 }
    to = [ planned.end_at, race.chequered_flag_at ].min
    "left: #{percent.(planned.start_at)}%; width: #{percent.(to) - percent.(planned.start_at)}%"
  end
end
