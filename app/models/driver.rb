class Driver < ApplicationRecord
  belongs_to :race

  has_many :stints, dependent: :nullify
  has_many :driver_availabilities, dependent: :destroy
end
