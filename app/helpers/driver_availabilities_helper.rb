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

  # Desktop lane fill, as the redesign board draws it: solid colours, faded in Edit Stints.
  LANE_COLOURS = {
    nil         => "bg-transparent",
    "open"      => "bg-green-700",
    "tentative" => "bg-yellow-700",
    "blocked"   => "bg-[repeating-linear-gradient(45deg,var(--color-red-800)_0_5px,var(--color-zinc-700)_5px_10px)]"
  }.freeze

  # A Driver's Availability over a Stint: the side panel's Driver buttons colour it so.
  VERDICT_COLOURS = {
    "open"      => "text-green-300",
    "tentative" => "text-yellow-400",
    "blocked"   => "text-red-400",
    "not set"   => "text-zinc-400"
  }.freeze

  NOT_SET = [ "clear", "not set" ].freeze # the Clear status and a Driver's verdict for a Stint

  def slot_colours(status, colours = SLOT_COLOURS) = colours.fetch(status.in?(NOT_SET) ? nil : status)

  def slot_colours_json(colours = SLOT_COLOURS) = colours.except(nil).merge(NOT_SET.index_with { colours[nil] }).to_json

  # A half-hour's status as its label says it, keyed as the lanes' data-status ("clear" when it has none).
  def status_names
    { "open" => t("shared.statuses.open"), "tentative" => t("shared.statuses.tentative"),
      "blocked" => t("shared.statuses.blocked"), "clear" => t("shared.statuses.not_set") }
  end

  # The same on the desktop lanes, which say "Not filled in".
  def lane_status_names = status_names.merge("clear" => t("shared.statuses.not_filled_in"))

  # The status pickers: what each sets.
  def tool_names = status_names.merge("clear" => t("shared.statuses.clear"))

  # Hours of the Race a Driver has no Availability for, as the page writes them: "13", "0.5", "0".
  def hours_to_fill(driver, slots, slot_map) = format("%g", slots.count { !slot_map[[ driver.id, it.to_i ]] } / 2.0)

  # What the lane under a dragged Stint says, by verdict (lanes_controller).
  def drag_verdicts
    { "open" => t("driver_availabilities.lanes.verdicts.open"), "tentative" => t("driver_availabilities.lanes.verdicts.tentative"),
      "blocked" => t("driver_availabilities.lanes.verdicts.blocked"), "not set" => t("shared.statuses.not_filled_in"),
      "unassigned" => t("driver_availabilities.lanes.verdicts.unassigned") }
  end

  # A Stint block's place on a lane, as % of the lane (all its slots), less a 2px gap; cut at the flag.
  def lane_position(race, planned)
    first = DriverAvailability.slot_start(race.green_flag_at)
    span = DriverAvailability.slots(first, race.chequered_flag_at).size * DriverAvailability::SLOT
    percent = ->(at) { (at - first) / span * 100 }
    to = [ planned.end_at, race.chequered_flag_at ].min
    "left: #{percent.(planned.start_at)}%; width: max(2px, #{percent.(to) - percent.(planned.start_at)}% - 2px)"
  end
end
