module DriverAvailabilitiesHelper
  # Slot and legend colours by status; nil is not set (no entry). Blocked is hatched.
  SLOT_COLOURS = {
    nil         => "bg-zinc-800 border-zinc-700 hover:border-zinc-500 text-zinc-500",
    "open"      => "bg-green-500/25 border-green-500/50 hover:border-green-400 text-green-200",
    "tentative" => "bg-amber-400/25 border-amber-400/50 hover:border-amber-300 text-amber-200",
    "blocked"   => "bg-red-500/25 bg-[image:repeating-linear-gradient(45deg,rgb(239_68_68/0.45)_0_3px,transparent_3px_7px)] border-red-500/50 hover:border-red-400 text-red-200"
  }.freeze

  def slot_colours(status) = SLOT_COLOURS.fetch(status)

  # A Stint block's place on a lane: rem from the Green Flag, LANE_REM per slot; cut at the flag.
  LANE_REM = 2
  def lane_position(race, planned)
    rem = ->(at) { (at - race.green_flag_at) / DriverAvailability::SLOT * LANE_REM }
    to = [ planned.end_at, race.chequered_flag_at ].min
    "left: #{rem.(planned.start_at)}rem; width: #{rem.(to) - rem.(planned.start_at)}rem"
  end
end
