class DriverAvailability < ApplicationRecord
  SLOT = 30.minutes.to_i # Availability is in 30-minute Real Time slots, in seconds

  # The slot a moment falls in.
  def self.slot_start(at) = Time.zone.at(at.to_i - at.to_i % SLOT)

  # Availabilities keyed [driver_id, slot start as epoch seconds].
  def self.by_slot(availabilities) = availabilities.index_by { [ it.driver_id, it.window_start_at.to_i ] }

  belongs_to :driver
  belongs_to :race
  validate { errors.add(:driver, "must be in this race") if driver && driver.race_id != race_id }

  enum :status, { open: 0, tentative: 1, blocked: 2 }, default: :open

  validates :window_start_at, presence: true
  validates :window_end_at, presence: true
end
