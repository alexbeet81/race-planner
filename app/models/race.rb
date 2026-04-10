class Race < ApplicationRecord
  has_many :drivers, dependent: :destroy
  has_many :stints, dependent: :destroy

  validates :name, presence: true
end
