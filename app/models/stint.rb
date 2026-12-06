class Stint < ApplicationRecord
  include FuelMode

  belongs_to :driver, optional: true
  belongs_to :race
  validate { errors.add(:driver, "must be in this race") if driver && driver.race_id != race_id }
end
