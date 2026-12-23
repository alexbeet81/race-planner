require "application_system_test_case"

# Race one: Green Flag 08:00 UTC at 08:00 Time of Day, 24h, 108.9 L / 3.71 L per lap (29 laps), 74 s pit.
# Alex (Europe/London) is on Stint 1 with a Night Reference Lap of 1:59.5: 2:00.707 in the Morning.
class StintsTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @alex = drivers(:one)
  end

  teardown { page.current_window.resize_to(1400, 1400) }

  def add_driver(name, morning_lap = nil)
    @race.drivers.create!(name:).tap do |driver|
      driver.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: morning_lap) if morning_lap
    end
  end

  test "the grid has a row per Stint with its columns, and the actual columns wait for the race" do
    travel_to Time.zone.parse("2026-09-18 08:00")
    visit race_stints_url(@race)

    within "#stint_1" do
      assert_select "Driver for Stint 1", selected: "Alex"
      assert_selector "[data-column=start]", text: "08:00"
      assert_selector "[data-column=time_of_day]", text: "08:00"
      assert_selector "[data-column=planned_end]", text: "08:59" # 29 × 120.707 + 74 s
      assert_selector "[data-column=laps]", text: "29"
      assert_selector "[data-column=lap_time]", text: "2:00.707"
      assert_text "09:00–09:59" # Alex's Local Time
      assert_no_text "In-Lap" # the actual columns wait for the race
    end
    within "#stint_2" do # unassigned, still in every Driver's Local Time
      assert_text "Alex 09:59–"
      assert_selector "[data-column=warnings]", text: "No Driver"
    end
    assert_selector "[role=row][id^='stint_']", minimum: 20
    assert_selector "[role=columnheader]", text: /pace adj\. \(s\)/i
  end

  test "Fuel and Tyres are one-click toggles that autosave" do
    visit race_stints_url(@race)

    within "#stint_2" do
      assert_text "STD"
      check "Fuel-save for Stint 2"
      assert_text "SAVE"
      check "Change tyres for Stint 2"
    end
    assert_text "Stint 2: Change tyres"
    assert_equal [ "fuel_save", true ], @race.stints.find_by(number: 2).then { [ it.fuel_mode, it.change_tyres ] }
  end

  test "arrow keys move between the grid's cells, leaving left and right to text fields" do
    visit race_stints_url(@race)

    find_field("Driver for Stint 1").send_keys(:down)
    assert_equal "Driver for Stint 2", focused_label
    assert_select "Driver for Stint 1", selected: "Alex" # the arrow moved, it didn't change the Driver
    send_keys :right
    assert_equal "Fuel-save for Stint 2", focused_label
    send_keys :right, :right
    assert_equal "Pace Adjustment for Stint 2", focused_label
    send_keys :left # left to the text field
    assert_equal "Pace Adjustment for Stint 2", focused_label
    send_keys :up
    assert_equal "Pace Adjustment for Stint 1", focused_label
  end

  def focused_label
    evaluate_script("document.activeElement.labels[0].textContent").strip
  end

  test "changing a Stint's Driver recalculates later Stints" do
    add_driver "Jo", "1:50.0"
    visit race_stints_url(@race)

    within "#stint_1" do
      select "Jo", from: "Driver" # saves on change
      assert_no_button "Save"
    end

    assert_text "Stint 1: Driver → Jo"
    # 29 × 110 + 74 = 3264 s
    within("#stint_2 [data-column=start]") { assert_text "08:54" }
  end

  test "recording an Actual End shifts every later Stint" do
    travel_to Time.zone.parse("2026-09-19 08:30") # the actual columns show once the race is running
    visit race_stints_url(@race)

    within "#stint_1" do
      fill_in "Actual End", with: "09:10\n" # Enter saves
    end
    assert_text "Stint 1: Actual End → 09:10"
    within("#stint_1") { fill_in "Actual Laps", with: "29\n" }

    assert_text "Stint 1: Actual Laps → 29"
    within("#stint_2 [data-column=start]") { assert_text "09:10" }
  end

  test "the last Stint shows the fuel needed to reach the flag" do
    visit race_stints_url(@race)

    within(all("[role=row][id^='stint_']").last) do
      assert_selector "[data-column=laps]", text: /\d+ → flag/
      assert_text(/Fuel to the flag: standard [\d.]+ L \([\d.]+ L with a lap spare\) · fuel-save [\d.]+ L/)
    end
    assert_text "Fuel to the flag", count: 1
  end

  test "a Driver can't be put on a Stint without a standard Reference Lap" do
    add_driver "Jo"
    visit race_stints_url(@race)

    within "#stint_2" do
      select "Jo", from: "Driver"
    end

    within "#stint_2" do # refused in place, the choice kept until Esc puts back the saved one
      assert_text "Not saved: Driver needs a standard Reference Lap first"
      assert_select "Driver", selected: "Jo"
      find_field("Driver").send_keys(:escape)
      assert_select "Driver", selected: "Unassigned"
    end
    assert_nil @race.stints.find_by(number: 2)
  end

  test "a Driver on a Stint can't remove their last standard Reference Lap" do
    visit race_driver_url(@race, @alex)

    fill_in "Night standard", with: ""
    find_field("Night standard").send_keys(:enter)

    assert_text "Not saved: Alex is on a Stint, so needs at least one standard Reference Lap"
    visit race_driver_url(@race, @alex)
    assert_field "Night standard", with: "1:59.5"
  end
  test "the summary shows expected total laps and each Driver's laps against Fair Share" do
    add_driver "Jo", "1:50.0" # on no Stint: not shown, not in the divisor
    visit race_stints_url(@race)

    total = find("#expected_total_laps").text.to_i
    assert_operator total, :>, 29 * 4 # Alex alone is short of ¼ of the race
    within("#fair_share") do
      assert_text "ALE"
      assert_text(/ALE\s+1 Stint · 29 laps/)
      assert_text "Below (#{(total / 4.0).ceil})"
      assert_no_text "Jo"
    end

    travel_to Time.zone.parse("2026-09-19 08:30")
    visit race_stints_url(@race)
    within "#stint_1" do
      fill_in "Actual Laps", with: "20\n"
    end

    assert_text "Stint 1: Actual Laps → 20"
    assert_selector "#expected_total_laps", text: (total - 9).to_s
    within("#fair_share") { assert_text(/ALE\s+1 Stint · 20 laps/) }
  end

  # Layout: what scrolls, what stays in view and what lines up, at a laptop's width.
  def visit_at(width, height = 768)
    page.current_window.resize_to(width, height) # one window: the grid has a single browser slot
    visit race_stints_url(@race)
    assert_selector "#stint_1"
  end

  def overflow(selector) = evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('#{selector}'))")

  def edge(selector, side) = evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().#{side}")

  def assert_headings_below_tabs
    assert_in_delta edge("nav[aria-label='Race pages']", "bottom"), edge("#stint_grid [role=columnheader]", "top"), 15 # the strip's padding
    assert_equal 0, edge("nav[aria-label='Race pages']", "top")
  end

  # Waits for the headings to catch up: they follow the table a frame later.
  def assert_heading_over_column(name, column)
    heading = find("[role=columnheader]", text: /\A#{name}\z/i)
    page.document.synchronize(5, errors: [ Minitest::Assertion ]) do
      assert_in_delta edge("#stint_1 [data-column=#{column}]", "right"), heading.evaluate_script("this.getBoundingClientRect().right"), 1
    end
  end

  test "before the race neither the page nor the table scrolls sideways on a laptop" do
    travel_to Time.zone.parse("2026-09-18 08:00")
    [ [ "Bartholomew", "America/New_York" ], [ "Jo", "Asia/Kolkata" ], [ "Kim", "Australia/Adelaide" ] ].each do |name, time_zone|
      @race.drivers.create!(name:, time_zone:)
    end

    [ 1366, 1440 ].each do |width|
      visit_at width
      assert_text "Fuel to the flag"
      assert_operator overflow("html"), :<=, 0
      assert_operator overflow("#stint_rows"), :<=, 0
      assert_equal [], evaluate_script(<<~JS), "text spilling out of its column at #{width}px"
        [ ...document.querySelectorAll("#stint_grid [data-column], #stint_grid [role=columnheader]") ].filter((cell) => {
          const text = document.createRange()
          text.selectNodeContents(cell)
          return text.getBoundingClientRect().right > cell.getBoundingClientRect().right + 1
        }).map((cell) => cell.textContent.trim())
      JS
    end
  end

  test "the whole page scrolls down, with the headings pinned below the tabs and clear of the focused cell" do
    visit_at 1366
    find_field("Driver for Stint 12").send_keys(:down)
    execute_script("document.querySelector('#stint_13').scrollIntoView({ block: 'start' })")

    assert_operator evaluate_script("window.scrollY"), :>, 0
    assert_headings_below_tabs
    send_keys :up
    assert_equal "Driver for Stint 12", focused_label
    assert_operator evaluate_script("document.activeElement.getBoundingClientRect().top"), :>=, edge("#stint_headings", "bottom")

    page.current_window.resize_to(660, 768) # narrow enough for the tabs to wrap
    execute_script("document.querySelector('#stint_13').scrollIntoView({ block: 'start' })")
    page.document.synchronize(5, errors: [ Minitest::Assertion ]) { assert_headings_below_tabs }
  end

  test "during the race only the table scrolls sideways, its headings and warnings with it, and a refresh keeps the place" do
    travel_to Time.zone.parse("2026-09-19 08:30")
    visit_at 1366
    assert_operator overflow("#stint_rows"), :>, 0
    assert_operator overflow("html"), :<=, 0

    find_field("Actual In-Lap for Stint 1").send_keys("") # focusing it brings it into view
    scrolled = evaluate_script("document.querySelector('#stint_rows').scrollLeft")
    assert_operator scrolled, :>, 0
    assert_heading_over_column "Laps", "laps"
    assert_operator edge("#stint_2 [data-column=warnings]", "left"), :>=, edge("#stint_rows", "left")
    assert_operator edge("#stint_2 [data-column=warnings]", "right"), :<=, edge("#stint_rows", "right")

    @race.stints.create!(number: 2, driver: @alex) # a teammate's change
    execute_script("Turbo.session.refresh(location.href)")
    assert_no_selector "#stint_2", text: "No Driver"
    assert_equal scrolled, evaluate_script("document.querySelector('#stint_rows').scrollLeft")
    assert_heading_over_column "Laps", "laps"
  end

  test "a warning sits beneath its Stint's cells, and only a Stint with one has the line" do
    DriverAvailability.slots(@race.green_flag_at, @race.green_flag_at + 1.hour).each do |slot|
      @race.driver_availabilities.create!(driver: @alex, status: :open, window_start_at: slot, window_end_at: slot + 30.minutes)
    end
    visit_at 1366

    assert_no_selector "#stint_1 [data-column=warnings]"
    assert_selector "#stint_2 [data-column=warnings]", text: "No Driver"
    assert_operator edge("#stint_2 [data-column=warnings]", "top"), :>=, edge("#stint_2 select", "bottom")
    assert_operator edge("#stint_2 [data-column=warnings]", "bottom"), :<=, edge("#stint_2", "bottom")

    within("#stint_2") { select "Alex", from: "Driver" }
    assert_no_selector "#stint_2 [data-column=warnings]", text: "No Driver"
  end
end
