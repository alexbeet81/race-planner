module DriverAvailabilitiesHelper
  # Phone half-hour buttons, filled by status as the timing board draws them; nil is not set (no entry).
  SLOT_COLOURS = {
    nil         => "bg-[#18181b] text-[#a1a1aa] border-dashed border-[#3f3f46]",
    "open"      => "bg-[#14532d] text-[#86efac] border-transparent",
    "tentative" => "bg-[#713f12] text-[#fde047] border-transparent",
    "blocked"   => "bg-[#7f1d1d] text-[#fca5a5] border-transparent"
  }.freeze

  # Phone team lanes, legend and status swatches: solid colours.
  SWATCH_COLOURS = {
    nil         => "bg-[#71717a]",
    "open"      => "bg-[#22c55e]",
    "tentative" => "bg-[#f59e0b]",
    "blocked"   => "bg-[#ef4444]"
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
