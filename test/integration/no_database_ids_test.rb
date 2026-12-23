require "test_helper"

# ADR 0001: no Driver's or Period's database ID reaches the client, on any page that names them.
class NoDatabaseIdsTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    # IDs no Stint number, lap count or time could match.
    driver = @race.drivers.create!(id: 424_242_421, name: "Jo", time_zone: "Europe/London")
    period = @race.time_of_day_periods.create!(id: 424_242_423, name: "Dusk", start_time_of_day: "18:00", factor: 1.01)
    driver.reference_laps.create!(time_of_day_period: period, fuel_mode: "standard", lap_time: 100)
    @race.stints.create!(number: 2, driver:)
    driver.driver_availabilities.create!(race: @race, status: "open", window_start_at: @race.green_flag_at,
                                         window_end_at: @race.green_flag_at + DriverAvailability::SLOT)
    patch race_chosen_driver_url(@race), params: { driver: driver.token }
  end

  test "pages naming Drivers and Periods carry their tokens, never their IDs" do
    pages = [ race_stints_path(@race), race_driver_availabilities_path(@race), race_stint_path(@race, 2),
              race_driver_availabilities_path(@race, driver_id: @race.drivers.first.token),
              race_drivers_path(@race), edit_race_path(@race) ] + @race.drivers.map { race_driver_path(@race, it) }

    pages.each do |page|
      get page
      assert_response :success
      assert_no_database_ids page
    end
  end

  private

  def assert_no_database_ids(page)
    ids = (@race.drivers.ids + @race.time_of_day_periods.ids).map(&:to_s)
    assert_includes ids, "424242421"
    leaks = Nokogiri::HTML(response.body).xpath("//@*").filter_map do |attribute|
      id = ids.find { attribute.value.match?(/(?<!\d)#{it}(?!\d)/) }
      "#{attribute.parent.name}[#{attribute.name}=#{attribute.value.truncate(80)}] has #{id}" if id
    end
    assert_empty leaks, "#{page} sends database IDs to the client"
  end
end
