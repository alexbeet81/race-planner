require "application_system_test_case"

# Availability at a phone's width: Team Availability, whose to edit, tap to paint and Fill a range.
# Race one: Green Flag 08:00 UTC, 24h; Alex (Europe/London, BST) on Stint 1 from 08:00; Night from 21:00 Time of Day.
class PhoneAvailabilityTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @alex = drivers(:one)
    @jo = @race.drivers.create!(name: "Jo")
    page.current_window.resize_to(390, 844) # one window: the grid has a single browser slot
  end

  teardown { page.current_window.resize_to(1400, 1400) }

  def pick_you(name)
    visit race_driver_availabilities_url(@race)
    select name, from: "Who are you?"
    click_on "Set"
  end

  test "Team Availability shows every Driver's lane with their Stints, and whose Availability to edit" do
    pick_you "Alex"

    assert_no_selector "#slot_#{@alex.id}_#{Time.utc(2026, 9, 19, 8).to_i}" # desktop grid hidden
    within "#team_availability" do
      assert_text "Team Availability"
      assert_text "Your Local Time (BST)"
      assert_selector "[aria-label='Alex (you): 24 h not set, 1 Stint']"
      assert_selector "[aria-label='Jo: 24 h not set, 0 Stints']"
    end

    assert_selector "a[aria-current=true]", text: /\AAlex \(you\)\s+24 h not set\z/
    assert_no_text "will see you changed it"
    assert_selector :button, "09:00 BST: Not set, Stint 1"
    assert_selector :button, "22:00 BST: Not set, Night" # 21:00 UTC is 21:00 Time of Day

    click_link "Jo"
    assert_text "Editing Jo's Availability. Jo will see you changed it."
  end

  test "tapping a slot paints it; Fill a range paints every half-hour between two taps" do
    pick_you "Alex"

    choose "Tentative"
    find(:button, "09:00 BST: Not set, Stint 1").click
    assert_selector :button, "09:00 BST: Tentative, Stint 1"
    assert @race.driver_availabilities.find_by(driver: @alex, window_start_at: Time.utc(2026, 9, 19, 8)).tentative?

    choose "Open"
    check "Fill a range"
    find(:button, "11:00 BST: Not set").click
    assert_text "Now tap the last half-hour"
    find(:button, "09:30 BST: Not set, Stint 1").click

    assert_selector :button, "10:30 BST: Open"
    assert_selector "a", text: /Alex \(you\)\s+21.5 h not set/
    assert_equal %w[tentative open open open open],
                 @race.driver_availabilities.where(driver: @alex).order(:window_start_at).last(5).map(&:status)

    choose "Clear"
    uncheck "Fill a range"
    find(:button, "11:00 BST: Open").click
    assert_selector :button, "11:00 BST: Not set"
  end
end
