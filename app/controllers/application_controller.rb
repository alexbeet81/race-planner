class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Slows anyone scripting guesses at Race Links (ADR 0001); counted per IP, per controller, in the cache.
  rate_limit to: 300, within: 1.minute

  # Remembered Races: this browser's list of Race tokens, most recent first.
  # Signed cookie: a 4 KB cookie fits 89 signed tokens, so the cap is 80.
  REMEMBERED_RACES_CAP = 80

  # Who are you: this browser's Driver per Race, { token => driver id }. Not authentication (ADR 0001).
  # Signed cookie: 50 entries keep it well under 4 KB.
  YOUR_DRIVERS_CAP = 50

  helper_method :remembered_races, :you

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
  def you(race = @race)
    race.drivers.find { it.id == your_driver_ids[race.token] }
  end

  def remember_you(race, driver)
    ids = your_driver_ids.except(race.token)
    ids[race.token] = driver.id if driver
    cookies.permanent.signed[:you] = { value: ids.to_a.last(YOUR_DRIVERS_CAP).to_h, httponly: true }
  end

  def your_driver_ids
    ids = cookies.signed[:you]
    ids.is_a?(Hash) ? ids : {}
  end
end
