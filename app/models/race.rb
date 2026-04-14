class Race < ApplicationRecord
  has_many :drivers, dependent: :destroy
  has_many :stints, dependent: :destroy
  has_many :driver_availabilities, dependent: :destroy
end
