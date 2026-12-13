require "test_helper"

class TimeOfDayPeriodsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
  end

  test "settings page lists the race's periods" do
    get edit_race_url(@race)
    assert_response :success
    assert_select "#time_of_day_periods input[value=Night]"
    assert_select "#time_of_day_periods input[value=Morning]"
  end

  test "adds a period" do
    assert_difference "@race.time_of_day_periods.count" do
      post race_time_of_day_periods_url(@race), params: { time_of_day_period: { name: "Dawn", start_time_of_day: "06:00", percent_slower: "2" } }
    end
    assert_redirected_to edit_race_url(@race)
  end

  test "an invalid period is refused with a message" do
    assert_no_difference "TimeOfDayPeriod.count" do
      post race_time_of_day_periods_url(@race), params: { time_of_day_period: { name: "Twin", start_time_of_day: "04:00", percent_slower: "-100" } }
    end
    assert_redirected_to edit_race_url(@race)
    assert_match "Start already starts another period", flash[:alert]
    assert_match "Factor must be greater than 0", flash[:alert]
  end

  test "edits a period" do
    patch race_time_of_day_period_url(@race, time_of_day_periods(:morning)),
          params: { time_of_day_period: { name: "Dawn", start_time_of_day: "05:30", percent_slower: "0.5" } }

    period = time_of_day_periods(:morning).reload
    assert_equal [ "Dawn", "05:30", 1.005 ], [ period.name, period.start_time_of_day.strftime("%H:%M"), period.factor.to_f ]
  end

  test "a start not typed as HH:MM is refused" do
    post race_time_of_day_periods_url(@race), params: { time_of_day_period: { name: "Dusk", start_time_of_day: "7pm", percent_slower: "0" } }
    assert_match "Start must be typed as HH:MM", flash[:alert]
  end

  test "removes a period, but never the last one" do
    delete race_time_of_day_period_url(@race, time_of_day_periods(:morning))
    assert_equal 1, @race.time_of_day_periods.count

    delete race_time_of_day_period_url(@race, time_of_day_periods(:night))
    assert_equal 1, @race.time_of_day_periods.count
    assert_equal "A race needs at least one Time-of-Day Period.", flash[:alert]
  end

  test "a period is named by its token, never its database ID" do
    period = time_of_day_periods(:morning)
    assert_equal "/races/#{@race.token}/periods/#{period.token}", race_time_of_day_period_path(@race, period)

    get edit_race_url(@race)
    assert_select "#time_of_day_period_#{period.token}"
    assert_select "[id$='_#{period.id}'], [action$='/#{period.id}']", count: 0
  end

  test "an integer ID returns 404 on update and delete" do
    period = time_of_day_periods(:morning)
    patch "/races/#{@race.token}/periods/#{period.id}", params: { time_of_day_period: { name: "Hijack" } }
    assert_response :not_found
    assert_no_difference("TimeOfDayPeriod.count") { delete "/races/#{@race.token}/periods/#{period.id}" }
    assert_response :not_found
  end

  test "a period token from another race returns 404 on update and delete" do
    patch race_time_of_day_period_url(races(:two), time_of_day_periods(:morning)), params: { time_of_day_period: { name: "Hijack" } }
    assert_response :not_found
    assert_no_difference("TimeOfDayPeriod.count") { delete race_time_of_day_period_url(races(:two), time_of_day_periods(:morning)) }
    assert_response :not_found
  end

  test "every new period gets a unique token" do
    a = @race.time_of_day_periods.create!(name: "Dawn", start_time_of_day: "06:00", factor: 1)
    b = @race.time_of_day_periods.create!(name: "Dusk", start_time_of_day: "19:00", factor: 1)
    assert a.token.present?
    assert_not_equal a.token, b.token
  end

  test "a period can't take a Driver on a Stint's last standard Reference Lap with it" do
    driver = drivers(:one) # its only Reference Lap is a standard one at Night
    @race.stints.find_or_create_by!(number: 1).update!(driver:)

    assert_no_difference("TimeOfDayPeriod.count") { delete race_time_of_day_period_url(@race, time_of_day_periods(:night)) }
    assert_equal "Alex is on a Stint and would have no standard Reference Lap left", flash[:alert]

    driver.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "2:00")
    assert_difference("TimeOfDayPeriod.count", -1) { delete race_time_of_day_period_url(@race, time_of_day_periods(:night)) }
  end

  test "a refused autosave answers 422 with the reason" do
    patch race_time_of_day_period_url(@race, time_of_day_periods(:morning)), params: { time_of_day_period: { start_time_of_day: "7pm" } }
    assert_response :unprocessable_entity
    assert_match "Start must be typed as HH:MM", response.body
  end
end
