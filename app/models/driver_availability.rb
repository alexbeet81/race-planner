class DriverAvailability < ApplicationRecord
  SLOT = 30.minutes.to_i # Availability is in 30-minute Real Time slots, in seconds

  # The slot a moment falls in.
  def self.slot_start(at) = Time.zone.at(at.to_i - at.to_i % SLOT)

  # The start of every slot from the one `from` falls in up to (not including) `to`.
  def self.slots(from, to) = (slot_start(from).to_i...to.to_i).step(SLOT).map { Time.zone.at(it) }

  # Availabilities keyed [driver_id, slot start as epoch seconds].
  def self.by_slot(availabilities) = availabilities.index_by { [ it.driver_id, it.window_start_at.to_i ] }

  belongs_to :driver
  belongs_to :race
  validate { errors.add(:driver, "must be in this race") if driver && driver.race_id != race_id }

  enum :status, { open: 0, tentative: 1, blocked: 2 }, default: :open
  SLOT_STATUSES = [ *statuses.keys, "clear" ].freeze # what a slot can be set to; "clear" removes it
  LANE_TOOLS = [ "stints", *SLOT_STATUSES ].freeze # the desktop lanes' tool row: pick up Stints, or Set Availability

  validates :window_start_at, presence: true
  validates :window_end_at, presence: true
end
