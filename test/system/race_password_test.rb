require "application_system_test_case"

class RacePasswordTest < ApplicationSystemTestCase
  setup { @race = races(:one) }

  test "the Share modal turns the password on, shows it, makes a new one and turns it off" do
    visit race_stints_url(@race)
    click_on "Share"
    within("#share_dialog") do
      assert_checked_field "Anyone with the link"
      choose "Link + password"
      assert_text "••••-••••"
      assert_checked_field "Link + password"
      first = @race.reload.display_password
      assert_no_text first
      click_on "Show"
      assert_text first

      dismiss_confirm { click_on "Make a new password" }
      assert_text first
      accept_confirm(/locks out every other browser/) { click_on "Make a new password" }
      assert_no_text first
      assert_text @race.reload.display_password

      dismiss_confirm("Anyone with the link will be able to open this race again.") { choose "Anyone with the link" }
      assert_checked_field "Link + password"
      accept_confirm { choose "Anyone with the link" }
      assert_no_selector "#share_password"
      assert_checked_field "Anyone with the link"
      choose "Link + password" # a fresh password starts hidden
      assert_text "••••-••••"
      find("[aria-label=Close]").click
    end
    assert_selector "#share_button svg"
    within("#presence") { assert_selector "[aria-label='Just looking (you)']", count: 1 } # joined again on the new stream
  end

  test "an open page lands on the prompt when a teammate protects the Race, and stays live once unlocked" do
    visit race_stints_url(@race)
    within("#presence") { assert_selector "[role=img]", count: 1 }
    @race.change_password("k7mqx4tp")
    assert_text "This race is locked"
    assert_no_text @race.name

    fill_in "Race password", with: "nope\n"
    assert_text "That's not the password."
    fill_in "Race password", with: "K7MQ X4TP"
    click_on "Unlock"
    assert_selector "h1", text: @race.name
    within("#presence") { assert_selector "[role=img]", count: 1 }

    assert_selector "turbo-cable-stream-source[connected]", visible: :all
    @race.update!(name: "Renamed 24h")
    assert_selector "h1", text: "Renamed 24h"
  end
end
