require "test_helper"

class RememberedRacesTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    @other = races(:two)
  end

  def remembered_tokens
    ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash).encrypted[:remembered_races].split(".")
  end

  def remember_tokens(tokens, kind: :encrypted)
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar.public_send(kind)[:remembered_races] = tokens.join(".")
    cookies[:remembered_races] = jar[:remembered_races]
  end

  def your_races
    get root_url
    css_select("#your-races li a").map(&:text)
  end

  test "home page has no list until a race is created or opened" do
    assert_empty your_races
  end

  test "creating or opening a race adds it, most recent first" do
    post races_url, params: { wizard: wizard_answers }
    get race_stints_url(@race)
    get race_drivers_url(@other)

    assert_equal [ "Spa 24h", "Britcar 24h", "Le Mans" ], your_races
  end

  test "the list is kept in a permanent cookie, so it survives a browser restart" do
    get race_stints_url(@race)

    set_cookie = Array(response.headers["Set-Cookie"]).join("\n")
    assert_match(/remembered_races=.*expires=/i, set_cookie)
    assert_match(/httponly/i, set_cookie)

    open_session do |restarted|
      restarted.cookies[:remembered_races] = cookies[:remembered_races]
      restarted.get root_url
      assert_equal [ "Britcar 24h" ], restarted.css_select("#your-races li a").map(&:text)
    end
  end

  test "forget removes a race from this browser only; its Share Link still works and re-adds it" do
    get race_stints_url(@race)
    get race_stints_url(@other)

    delete forget_race_url(@race)
    assert_redirected_to root_url
    assert_equal [ "Spa 24h" ], your_races

    get race_stints_url(@race)
    assert_response :success
    assert_equal [ "Britcar 24h", "Spa 24h" ], your_races
  end

  test "past the cap, the oldest race is dropped" do
    cap = ApplicationController::REMEMBERED_RACES_CAP
    old = Array.new(cap) { |i| "oldtoken#{i}" }
    remember_tokens(old)

    get race_stints_url(@race)

    tokens = remembered_tokens
    assert_equal cap, tokens.size
    assert_equal @race.token, tokens.first
    assert_not_includes tokens, old.last
  end

  test "a full list still fits in one cookie" do
    remember_tokens Array.new(ApplicationController::REMEMBERED_RACES_CAP) { Race.generate_unique_secure_token }
    get race_stints_url(@race)
    assert_response :success
  end

  test "an old signed cookie still lists its Races, in order, and is encrypted on the first visit" do
    remember_tokens [ @other.token, @race.token ], kind: :signed
    signed = cookies[:remembered_races]

    assert_equal [ "Spa 24h", "Britcar 24h" ], your_races
    assert_not_equal signed, cookies[:remembered_races]
    assert_equal [ @other.token, @race.token ], remembered_tokens
    assert_match(/remembered_races=.*expires=/i, Array(response.headers["Set-Cookie"]).join("\n"))
    assert_equal [ "Spa 24h", "Britcar 24h" ], your_races
  end

  test "opening a Race with an old signed cookie keeps the Races already in it" do
    remember_tokens [ @other.token ], kind: :signed
    get race_stints_url(@race)
    assert_equal [ @race.token, @other.token ], remembered_tokens
  end

  test "a tampered cookie is ignored" do
    cookies[:remembered_races] = races(:one).token
    assert_empty your_races
  end

  test "deleted races don't appear" do
    get race_stints_url(@race)
    get race_stints_url(@other)
    @other.destroy!

    assert_equal [ "Britcar 24h" ], your_races
  end
end
