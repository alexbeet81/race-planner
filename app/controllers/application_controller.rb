class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Slows anyone scripting guesses at Share Links (ADR 0001); counted per IP, per controller, in the cache.
  rate_limit to: 300, within: 1.minute

  # Remembered Races: this browser's list of Race tokens, most recent first.
  # Signed cookie: a 4 KB cookie fits 89 signed tokens, so the cap is 80.
  REMEMBERED_RACES_CAP = 80

  # Who are you: this browser's Driver per Race, { Race token => Driver token }. Not authentication (ADR 0001).
  # Signed cookie: 50 entries keep it well under 4 KB.
  CHOSEN_DRIVERS_CAP = 50

  helper_method :remembered_races, :chosen_driver

  private

  # This browser tab's id (presence_controller), sent as X-Presence-Id. It holds edit locks (EditLock).
  def presence_id = request.headers["X-Presence-Id"]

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
    cookies.signed[:remembered_races].to_s.split(".").first(REMEMBERED_RACES_CAP)
  end

  def save_remembered_race_tokens(tokens)
    cookies.permanent.signed[:remembered_races] = { value: tokens.first(REMEMBERED_RACES_CAP).join("."), httponly: true }
  end

  # This browser's Driver of the Race, or nil when "just looking".
  def chosen_driver(race = @race)
    race.drivers.find { it.token == chosen_driver_tokens[race.token] } # an old cookie holds an integer: no match
  end

  def remember_chosen_driver(race, driver)
    tokens = chosen_driver_tokens.except(race.token)
    tokens[race.token] = driver.token if driver
    cookies.permanent.signed[:chosen_drivers] = { value: tokens.to_a.last(CHOSEN_DRIVERS_CAP).to_h, httponly: true }
  end

  def chosen_driver_tokens
    tokens = cookies.signed[:chosen_drivers]
    tokens.is_a?(Hash) ? tokens : {}
  end
end
