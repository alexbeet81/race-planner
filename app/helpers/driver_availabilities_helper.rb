module DriverAvailabilitiesHelper
  # Phone half-hour buttons, filled by status as the timing board draws them; nil is not set (no entry).
  SLOT_COLOURS = {
    nil         => "bg-zinc-900 text-zinc-400 border-dashed border-zinc-700",
    "open"      => "bg-green-900 text-green-300 border-transparent",
    "tentative" => "bg-yellow-900 text-yellow-300 border-transparent",
    "blocked"   => "bg-red-900 text-red-300 border-transparent"
  }.freeze

  # Phone team lanes, legend and status swatches: solid colours.
  SWATCH_COLOURS = {
    nil         => "bg-zinc-500",
    "open"      => "bg-green-500",
    "tentative" => "bg-amber-500",
    "blocked"   => "bg-red-500"
  }.freeze

  # Desktop lane fill, as the timing board draws it: solid colours, shown at 60%.
  LANE_COLOURS = {
    nil         => "bg-transparent",
    "open"      => "bg-green-900",
    "tentative" => "bg-yellow-900",
    "blocked"   => "bg-[repeating-linear-gradient(45deg,var(--color-red-900)_0_5px,var(--color-line)_5px_10px)]"
  }.freeze

  # A Driver's Availability over a Stint, as the side panel's Driver buttons say it.
  VERDICT_LABELS = {
    "open"      => [ "Open", "text-green-300" ],
    "tentative" => [ "Tentative", "text-yellow-400" ],
    "blocked"   => [ "Blocked", "text-red-400" ],
    "not set"   => [ "Not filled in", "text-zinc-400" ]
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
