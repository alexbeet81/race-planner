# A Stint row holds only what the team chose (Driver, Fuel Mode, tyres, Pace Adjustment) and what happened
# (actuals). Schedule works out the rest; a Stint the team hasn't touched has no row and uses the defaults.
class Stint < ApplicationRecord
  include TypedTimeParts
  include FuelMode

  belongs_to :driver, optional: true
  belongs_to :race

  scope :assigned, -> { where.not(driver_id: nil) }

  datetime_parts :actual_end_at, as: :actual_end

  validates :number, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :race_id }
  validates :actual_laps, :actual_in_lap, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validates :pace_adjustment, numericality: { in: -5..5, message: "must be between -5 and 5 seconds" }, allow_nil: true
  validate { errors.add(:driver, "must be in this race") if driver && driver.race_id != race_id }
  validate(if: :driver_id_changed?) { errors.add(:driver, "needs a standard Reference Lap first") if driver && !driver.standard_reference_lap? }
end
