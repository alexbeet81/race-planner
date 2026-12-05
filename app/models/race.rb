class Race < ApplicationRecord
  has_secure_token :token

  has_many :drivers, dependent: :destroy
  has_many :stints, dependent: :destroy
  has_many :driver_availabilities, dependent: :destroy

  # The Race Link: URLs carry the token, never the integer id (ADR 0001).
  def to_param = token

  def display_name = name.presence || "Untitled Race"

  # Deleting removes the Race for the whole team, so it needs the name typed out.
  def deletion_confirmed_by?(typed) = typed.to_s.strip.casecmp?(display_name.strip)
end
