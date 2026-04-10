class DriverAvailability < ApplicationRecord
  belongs_to :driver
  belongs_to :race

  enum :status, { open: 0, tentative: 1, blocked: 2 }, default: :open

  validates :window_start_at, presence: true
  validates :window_end_at, presence: true
end
