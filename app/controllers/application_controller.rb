class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Remembered Races: this browser's list of Race tokens, most recent first.
  # Signed cookie: a 4 KB cookie fits 89 signed tokens, so the cap is 80.
  REMEMBERED_RACES_CAP = 80

  helper_method :remembered_races

  private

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
end
