require "application_system_test_case"

class DriverAvailabilitiesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @driver = drivers(:one)
    @race.update!(session_start: Time.zone.parse("2026-04-10 20:00"), race_duration: 1.hour)
  end

  test "clicking a slot cycles its status" do
    visit race_driver_availabilities_url(@race)

    find(:button, "#{@driver.name} 20:00: Unavailable").click
    find(:button, "#{@driver.name} 20:00: Available").click
    find(:button, "#{@driver.name} 20:00: Tentative").click
    assert_selector :button, "#{@driver.name} 20:00: Blocked"
  end
end
