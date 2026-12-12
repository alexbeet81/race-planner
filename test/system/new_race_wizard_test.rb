require "application_system_test_case"

class NewRaceWizardTest < ApplicationSystemTestCase
  def stints_per_turn(count)
    find("button[name='pick[stints_per_turn]'][value='#{count}']").click
  end

  def driver_names(*names)
    names.each_with_index do |name, index|
      click_on "Add driver" if index.positive?
      fill_in "Driver #{index + 1} name", with: name
    end
  end

  test "from a Preset to a complete Schedule and a Share Link" do
    visit root_url
    click_on "Create Race Plan →"

    within("nav[aria-label=Steps]") { assert_selector "[aria-current=step]", text: "Event" }
    assert_text(/coming up next/i)
    click_on "Le Mans 24"
    find("button[name='pick[slot]']", match: :first).click
    click_on "GT3"
    fill_in "Tank size (L)", with: "90"
    click_on "Next"

    driver_names "Alex", "Ted"
    fill_in "Driver 1 typical lap", with: "3:55.0"
    assert_field "Driver 2 typical lap", placeholder: Preset.find("le-mans-24").car_class("GT3").typical_lap
    click_on "Next"

    # Going back keeps every answer.
    click_on "Car Class"
    assert_field "Tank size (L)", with: "90"
    click_on "Drivers"
    assert_field "Driver 2 name", with: "Ted"
    within("aside") { assert_text "Alex and Ted" }

    click_on "Stints per turn"
    stints_per_turn 1
    assert_text "Nothing is saved until you press Create Race"
    assert_equal 0, Race.where(name: "Le Mans 24").count
    within("#review_stints") do
      assert_selector "tr:nth-child(1)", text: "Alex"
      assert_selector "tr:nth-child(2)", text: "Ted"
    end
    stints = all("#review_stints tr").size

    click_on "Create Race"
    assert_text "Le Mans 24 is ready"
    race = Race.find_by!(name: "Le Mans 24")
    assert_field "Share Link", with: race_stints_url(race)
    assert_equal [ 90, stints ], [ race.fuel_tank, race.stints.count ]

    click_on "Open the Schedule"
    assert_current_path race_stints_path(race)
    visit root_url
    within("#your-races") { assert_text(/le mans 24/i) }
  end

  test "a Custom race with typed timing" do
    visit new_race_url
    click_on "Custom race"
    within("nav[aria-label=Steps]") { assert_text "Timing" }
    fill_in "Race name", with: "League 6h"
    fill_in "Session Start (UTC)", with: Time.utc(2027, 2, 6, 12)
    fill_in "Green Flag (UTC)", with: Time.utc(2027, 2, 6, 12, 30)
    fill_in "Length (hours)", with: "6"
    fill_in "Time of Day at Green Flag", with: "14:00"
    click_on "Next"
    click_on "GT3"
    click_on "Next"
    driver_names "Sam"
    click_on "Next"
    stints_per_turn 2

    within("#review_stints") { assert_selector "tr", minimum: 2 }
    click_on "Create Race"

    assert_text "League 6h is ready"
    race = Race.find_by!(name: "League 6h")
    assert_field "Share Link", with: race_stints_url(race)
    assert_equal [ Time.utc(2027, 2, 6, 12, 30), 6.hours ], [ race.green_flag_at, race.race_duration ]
    assert Schedule.for(race).stints.all? { it.driver&.name == "Sam" }
  end
end
