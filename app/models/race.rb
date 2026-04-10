class Race < ApplicationRecord
  has_many :drivers, dependent: :destroy
  has_many :stints, dependent: :destroy
  has_many :driver_availabilities, dependent: :destroy

  validates :name, presence: true
end
