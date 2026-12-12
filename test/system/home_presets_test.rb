require "application_system_test_case"

class HomePresetsTest < ApplicationSystemTestCase
  test "upcoming Presets, soonest first, each starting the wizard on that event" do
    upcoming = Preset.all.select(&:next_slot)

    visit root_url
    within("#new-race") do
      assert_equal (upcoming.map(&:name) + [ "Custom race" ]).map(&:upcase), all("li a strong").map(&:text)
      click_on upcoming.first.name
    end

    within("nav[aria-label=Steps]") { assert_selector "[aria-current=step]", text: "Time slot" }
    within("aside") { assert_text upcoming.first.name }
  end
end
