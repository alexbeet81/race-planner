class Driver < ApplicationRecord
  belongs_to :race

  has_many :stints
  has_many :driver_availabilities
end
