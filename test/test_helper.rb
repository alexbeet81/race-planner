ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # A valid set of Race settings (the Britcar workbook's), as form params.
    def race_settings(**overrides)
      { name: "Le Mans", session_start_date: "2026-09-19", session_start_time: "07:00", green_flag_date: "2026-09-19", green_flag_time: "08:00",
        race_duration_hours: "24", race_duration_minutes: "0", green_flag_time_of_day: "08:00",
        fuel_tank: "108.9", fuel_per_lap: "3.71", pit_stop_time_minutes: "1", pit_stop_time_seconds: "14" }.merge(overrides)
    end

    # The header the Availability page sends with its saves: what it shows, read from the page last fetched.
    def availability_page(stint: nil, **choices)
      { "X-Availability-Page" => { choices:, stint:, parts: css_select("[data-part]").to_h { [ it["id"], it["data-part"] ] } }.to_json }
    end

    # The ids of the parts in a save's answer.
    def sent_parts = css_select("turbo-stream[action=replace]").map { it["target"] }

    # New Race wizard answers for a custom race named "Le Mans", as form params.
    def wizard_answers(**overrides)
      { preset: "custom", name: "Le Mans", session_start: "2026-09-19T07:00", green_flag_at: "2026-09-19T08:00", hours: "6",
        time_of_day: "08:00", car_class: "GT3", stints_per_turn: "2",
        drivers: { "0" => { name: "Alex", time_zone: "Europe/London", typical_lap: "" } } }.merge(overrides)
    end
  end
end
