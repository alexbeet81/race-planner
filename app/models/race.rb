class Race < ApplicationRecord
  include TypedTimeParts
  include FactorAsPercent

  # The workbook's periods: [name, start Time of Day, factor]. Its separate 00:00 Night isn't needed:
  # the last period runs on past midnight until the first one starts.
  DEFAULT_PERIODS = [
    [ "Morning", "04:00", 1.00 ],
    [ "Afternoon", "11:00", 1.01 ],
    [ "Evening", "18:00", 0.99 ],
    [ "Night", "21:00", 0.99 ]
  ].freeze

  # No lookalikes (0 1 i l o): it's read out over voice chat and typed on phones.
  PASSWORD_ALPHABET = [ *"2".."9", *"a".."z" ] - %w[i l o]

  has_secure_token :token
  encrypts :token, deterministic: true # a database copy holds no working Share Links; deterministic so find_by works

  encrypts :password # the Race Password; nil when the Share Link alone opens the Race

  has_many :drivers, dependent: :destroy
  has_many :stints, dependent: :destroy
  has_many :driver_availabilities, dependent: :destroy
  has_one :edit_lock, dependent: :delete
  has_many :time_of_day_periods, -> { order(:start_time_of_day) }, dependent: :destroy

  duration_parts :race_duration, :hours, :minutes
  duration_parts :pit_stop_time, :minutes, :seconds
  duration_parts :tyre_change_time, :minutes, :seconds
  datetime_parts :session_start
  datetime_parts :green_flag_at, as: :green_flag
  typed_time_of_day :green_flag_time_of_day
  factor_as_percent :fuel_save_factor, as: :fuel_save_percent_slower

  validates :session_start, :green_flag_at, :race_duration, :green_flag_time_of_day,
            :fuel_tank, :fuel_per_lap, :pit_stop_time, presence: true
  validates :fuel_tank, :fuel_per_lap, numericality: { greater_than: 0 }, allow_nil: true
  validates :fuel_save_fuel_per_lap, numericality: { greater_than: 0 }, allow_nil: true
  validates :fuel_save_factor, numericality: { greater_than: 0 }
  validate :sensible_settings

  before_validation :add_default_periods, on: :create

  # The Share Link: URLs carry the token, never the integer id (ADR 0001).
  def to_param = token

  def display_name = name.presence || "Untitled Race"

  def self.generate_password = SecureRandom.alphanumeric(8, chars: PASSWORD_ALPHABET)

  def display_password = password&.scan(/.{4}/)&.join("-")

  def password_matches?(typed)
    ActiveSupport::SecurityUtils.secure_compare(password, typed.to_s.downcase.gsub(/[^a-z0-9]/, ""))
  end

  # A fingerprint of the current password: a browser that holds it has unlocked the Race, until the password changes.
  def unlock_key
    password && OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "race password:#{token}:#{password}").first(16)
  end

  def unlocked_by?(key) = password.nil? || ActiveSupport::SecurityUtils.secure_compare(unlock_key, key.to_s)

  # nil turns protection off. Open pages still listen on the old stream, so that's the one told to refresh.
  def change_password(new_password)
    open_pages = live_stream
    update_attribute(:password, new_password) # skips validation: old settings mustn't stop a team locking its Race
    RaceUpdatesChannel.broadcast_refresh_to(open_pages)
  end

  # Names the Race's streams. The unlock key is part of it, so connections from before a password change hear nothing.
  def live_stream = [ token, unlock_key ].compact.join(":")

  # Its pages subscribe with `turbo_stream_from race.live_stream` through RaceUpdatesChannel.
  # The page that made the change ignores its own refresh (Turbo's request id).
  def refresh_open_pages = RaceUpdatesChannel.broadcast_refresh_to(live_stream)

  # Its children answer `race` too, so live updates find the Race the same way for every record.
  def race = self

  # When the Race ends ("the flag").
  def chequered_flag_at = green_flag_at + race_duration

  def started?(at = Time.current) = at >= green_flag_at
  def running?(at = Time.current) = started?(at) && at < chequered_flag_at

  # The in-sim clock at a Real Time; only its time of day (HH:MM) means anything.
  def time_of_day(at) = green_flag_time_of_day + (at - green_flag_at)

  def fuel_per_lap_for(fuel_mode) = (fuel_save_fuel_per_lap if fuel_mode.to_s.inquiry.fuel_save?) || fuel_per_lap

  # Deleting removes the Race for the whole team, so it needs the name typed out.
  def deletion_confirmed_by?(typed) = typed.to_s.strip.casecmp?(display_name.strip)

  # A new Race for the next event: settings, periods, Drivers, Reference Laps and the team's Stint choices,
  # moved to start on start_date. Actuals and Availability stay behind. Returns the copy, unsaved if invalid.
  def copy(name:, start_date:)
    shift = days_until(start_date)
    new_race = dup.tap do
      it.assign_attributes(token: Race.generate_unique_secure_token, password: nil, name:,
                           session_start: shift && session_start + shift, green_flag_at: shift && green_flag_at + shift)
    end

    transaction do
      periods = time_of_day_periods.to_h { [ it.id, new_race.time_of_day_periods.build(it.slice(:name, :start_time_of_day, :factor)) ] }
      raise ActiveRecord::Rollback unless new_race.save

      copied_drivers = drivers.includes(:reference_laps).to_h do |driver|
        copied = new_race.drivers.create!(driver.slice(:name, :time_zone, :colour, :max_stints_in_a_row))
        driver.reference_laps.each { copied.reference_laps.create!(it.slice(:fuel_mode, :lap_time, :starting_guess).merge(time_of_day_period: periods[it.time_of_day_period_id])) }
        [ driver.id, copied ]
      end
      stints.each { new_race.stints.create!(it.slice(:number, :fuel_mode, :change_tyres, :pace_adjustment).merge(driver: copied_drivers[it.driver_id])) }
    end
    new_race
  rescue ActiveRecord::RecordInvalid => invalid # a Driver, Reference Lap or Stint that won't copy: nothing is kept
    new_race.errors.add(:base, :record_not_copied, record: invalid.record.model_name.human, errors: invalid.record.errors.full_messages.to_sentence)
    new_race
  end

  private

  # Whole days from the Session Start's date to start_date ("2027-03-06"), or nil if that isn't a date.
  def days_until(start_date)
    (Date.iso8601(start_date.to_s) - session_start.to_date).days
  rescue Date::Error
    nil
  end

  def add_default_periods
    return if time_of_day_periods.any?

    DEFAULT_PERIODS.each do |name, start, factor|
      time_of_day_periods.build(name:, start_time_of_day: start, factor:)
    end
  end

  def sensible_settings
    errors.add(:green_flag_at, :before_session_start) if green_flag_at && session_start && green_flag_at < session_start
    errors.add(:race_duration, :not_positive) if race_duration && race_duration <= 0
    errors.add(:pit_stop_time, :not_positive) if pit_stop_time && pit_stop_time <= 0
    errors.add(:tyre_change_time, :negative) if tyre_change_time&.negative?
    { fuel_per_lap:, fuel_save_fuel_per_lap: }.each do |attribute, value|
      errors.add(attribute, :more_than_tank) if value && fuel_tank && value > fuel_tank
    end
  end
end
