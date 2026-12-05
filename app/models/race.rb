class Race < ApplicationRecord
  has_secure_token :token

  has_many :drivers, dependent: :destroy
  has_many :stints, dependent: :destroy
  has_many :driver_availabilities, dependent: :destroy

  # The Race Link: URLs carry the token, never the integer id (ADR 0001).
  def to_param = token
end
