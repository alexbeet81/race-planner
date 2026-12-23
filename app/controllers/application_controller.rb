class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Slows anyone scripting guesses at Share Links (ADR 0001); counted per IP, per controller, in the cache.
  rate_limit to: 300, within: 1.minute

  # Remembered Races: this browser's list of Race tokens, most recent first.
  # Encrypted cookie: 80 tokens come to about 4,000 of the 4,096 bytes a browser accepts.
  REMEMBERED_RACES_CAP = 80

  # Who are you: this browser's Driver per Race, { Race token => Driver token }. Not authentication (ADR 0001).
  # Encrypted cookie: 37 entries are the most a browser accepts, so 35 leaves some room.
  CHOSEN_DRIVERS_CAP = 35

  before_action :encrypt_signed_cookies

  helper_method :remembered_races, :chosen_driver

  private

  # This browser tab's id (presence_controller), sent as X-Presence-Id. It holds edit locks (EditLock).
  def presence_id = request.headers["X-Presence-Id"]

  # Browsers from before these cookies were encrypted: converted on their first visit. A signed read of an encrypted one is nil.
  def encrypt_signed_cookies
    remembered, chosen = cookies.signed[:remembered_races], cookies.signed[:chosen_drivers]
    save_remembered_race_tokens remembered.to_s.split(".") if remembered
    save_chosen_driver_tokens chosen if chosen.is_a?(Hash)
  end

  def remembered_races
    tokens = remembered_race_tokens
    races = Race.where(token: tokens).index_by(&:token)
    tokens.filter_map { races[it] }
  end

  def remember_race(race)
    save_remembered_race_tokens [ race.token, *remembered_race_tokens - [ race.token ] ]
  end

  def forget_race(token)
    save_remembered_race_tokens remembered_race_tokens - [ token ]
  end

  def remembered_race_tokens
    cookies.encrypted[:remembered_races].to_s.split(".").first(REMEMBERED_RACES_CAP)
  end

  def save_remembered_race_tokens(tokens)
    cookies.permanent.encrypted[:remembered_races] = { value: tokens.first(REMEMBERED_RACES_CAP).join("."), httponly: true }
  end

  # This browser's Driver of the Race, or nil when "just looking".
  def chosen_driver(race = @race)
    race.drivers.find { it.token == chosen_driver_tokens[race.token] } # an old cookie holds an integer: no match
  end

  def remember_chosen_driver(race, driver)
    tokens = chosen_driver_tokens.except(race.token)
    tokens[race.token] = driver.token if driver
    save_chosen_driver_tokens tokens
  end

  def chosen_driver_tokens
    tokens = cookies.encrypted[:chosen_drivers]
    tokens.is_a?(Hash) ? tokens : {}
  end

  def save_chosen_driver_tokens(tokens)
    cookies.permanent.encrypted[:chosen_drivers] = { value: tokens.to_a.last(CHOSEN_DRIVERS_CAP).to_h, httponly: true }
  end
end
