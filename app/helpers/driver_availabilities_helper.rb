module DriverAvailabilitiesHelper
  # Slot and legend colours by status; nil is not set (no entry). Blocked is hatched.
  SLOT_COLOURS = {
    nil         => "bg-zinc-800 border-zinc-700 hover:border-zinc-500 text-zinc-500",
    "open"      => "bg-green-500/25 border-green-500/50 hover:border-green-400 text-green-200",
    "tentative" => "bg-amber-400/25 border-amber-400/50 hover:border-amber-300 text-amber-200",
    "blocked"   => "bg-red-500/25 bg-[image:repeating-linear-gradient(45deg,rgb(239_68_68/0.45)_0_3px,transparent_3px_7px)] border-red-500/50 hover:border-red-400 text-red-200"
  }.freeze

  # Desktop lane fill, as the timing board draws it: solid colours, shown at 60%.
  LANE_COLOURS = {
    nil         => "bg-transparent",
    "open"      => "bg-[#14532d]",
    "tentative" => "bg-[#713f12]",
    "blocked"   => "bg-[repeating-linear-gradient(45deg,#7f1d1d_0_5px,#26262a_5px_10px)]"
  }.freeze

  # A Driver's Availability over a Stint, as the side panel's Driver buttons say it.
  VERDICT_LABELS = {
    "open"      => [ "Open", "text-[#86efac]" ],
    "tentative" => [ "Tentative", "text-[#facc15]" ],
    "blocked"   => [ "Blocked", "text-[#f87171]" ],
    "not set"   => [ "Not filled in", "text-[#a1a1aa]" ]
  }.freeze

  NOT_SET = [ "clear", "not set" ].freeze # the Clear tool and a Driver's verdict for a Stint

  def slot_colours(status, colours = SLOT_COLOURS) = colours.fetch(status.in?(NOT_SET) ? nil : status)

  def slot_colours_json(colours = SLOT_COLOURS) = colours.except(nil).merge(NOT_SET.index_with { colours[nil] }).to_json

  # A Stint block's place on a lane, as % of the lane (all its slots); cut at the flag.
  def lane_position(race, planned)
    first = DriverAvailability.slot_start(race.green_flag_at)
    span = DriverAvailability.slots(first, race.chequered_flag_at).size * DriverAvailability::SLOT
    percent = ->(at) { (at - first) / span * 100 }
    to = [ planned.end_at, race.chequered_flag_at ].min
    "left: #{percent.(planned.start_at)}%; width: #{percent.(to) - percent.(planned.start_at)}%"
  end
end
