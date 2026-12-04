require "application_system_test_case"

class RacesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
  end

  test "creating a race" do
    visit races_url
    click_on "Create Race Plan →"

    fill_in "race[name]", with: "Le Mans"
    click_on "Save"

    assert_text "Race was successfully created"
    assert_selector "h1", text: "LE MANS"
  end

  test "editing a race inline" do
    visit race_stints_url(@race)
    click_on "Edit"

    fill_in "race[name]", with: "Spa 24h"
    click_on "Save"

    assert_text "Race was successfully updated"
    assert_selector "h1", text: "SPA 24H"
  end

  test "deleting a race" do
    visit race_stints_url(@race)
    accept_confirm { click_on "Delete", match: :first }

    assert_current_path races_path
  end
end
