class Stint < ApplicationRecord
  belongs_to :driver, optional: true
  belongs_to :race
end
