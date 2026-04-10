class Driver < ApplicationRecord
  belongs_to :race

  has_many :stints
end
