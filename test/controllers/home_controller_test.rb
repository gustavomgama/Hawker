require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "says the hawker is working while online" do
    profile.go_online!

    get "/"

    assert_response :success
    assert_select "h1", "Your hawker is working"
  end

  test "announces the stall state inside a live region that outlives the swap" do
    get "/"

    assert_select "div[aria-live=polite] main#stall"
  end

  test "subscribes to the stall stream" do
    get "/"

    assert_select "turbo-cable-stream-source"
  end

  test "declares the page language so a screen reader picks the right voice" do
    get "/"

    assert_select "html[lang=en]"
  end

  test "says the hawker is not working while offline" do
    get "/"

    assert_response :success
    assert_select "h1", "Your hawker is not working"
  end

  test "prints no time next to a live map, because no ping would update it" do
    profile.go_online!
    Position.create!(latitude: -25.4284, longitude: -49.2733, created_at: Time.utc(2026, 11, 28, 14, 3))

    get "/"

    assert_select "#map-canvas", count: 1
    assert_select "p.last-seen", count: 0
  end

  test "shows the last recorded position while paused" do
    profile.go_online!
    Position.create!(latitude: -25.4284, longitude: -49.2733, created_at: Time.utc(2026, 11, 28, 14, 3))
    profile.pause!

    get "/"

    assert_select "p.last-seen", "Last seen at 14:03"
  end

  test "draws the hawker on a live map while broadcasting" do
    profile.go_online!
    Position.create!(latitude: -25.4284, longitude: -49.2733)

    get "/"

    assert_select "#map-canvas[data-controller=map] #hawker-fix[data-latitude='-25.4284'][data-longitude='-49.2733']"
    assert_select "a[href='https://www.openstreetmap.org/copyright']"
  end

  test "draws no map while paused" do
    profile.go_online!
    Position.create!(latitude: -25.4284, longitude: -49.2733)
    profile.pause!

    get "/"

    assert_select "#map", count: 0
    assert_select "p.hint", count: 0
  end

  test "waits for a position instead of drawing an empty map" do
    profile.go_online!

    get "/"

    assert_select "#map-waiting"
    assert_select "#map-canvas", count: 0
  end

  test "shows the state of the stop this browser asked for" do
    profile.go_online!

    post stops_path, params: { stop: { customer_name: "Ana", address: "Rua A 10" } }
    follow_redirect!

    assert_select "#stop-card", text: /Rua A 10/
    assert_select "#stop-card", text: /Waiting for the hawker to accept/
  end

  test "counts the stops ahead once the hawker accepts" do
    profile.go_online!
    post stops_path, params: { stop: { customer_name: "Ana", address: "Rua A 10" } }
    mine = Stop.last
    other = Stop.request!(customer_name: "Bia", address: "Rua B 20")
    other.accept!
    mine.accept!

    get "/"

    assert_select "#stop-card", text: /1 stop ahead/
  end

  test "tells the customer about how long until the hawker reaches them" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    post stops_path, params: { stop: { customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.009 } }
    Stop.last.accept!

    get "/"

    assert_select "#stop-card", text: /About 10 min away/
    assert_select "#stop-card", text: /ahead/, count: 0
  end

  test "says the hawker is at the address once it arrives" do
    profile.go_online!
    post stops_path, params: { stop: { customer_name: "Ana", address: "Rua A 10" } }
    stop = Stop.last
    stop.accept!
    stop.arrive!

    get "/"

    assert_select "#stop-card", text: /at your address/
  end

  test "closes the card when the hawker stops working" do
    profile.go_online!
    post stops_path, params: { stop: { customer_name: "Ana", address: "Rua A 10" } }

    profile.go_offline!
    get "/"

    assert_select "#stop-card", text: /Rua A 10/
    assert_select "#stop-card", text: /closed/
    assert_select "#stop-card", text: /Waiting/, count: 0
  end

  test "shows no card to a browser that never asked" do
    profile.go_online!

    get "/"

    assert_select "#stop-card", count: 0
  end

  test "says nothing about position while offline" do
    Position.create!(latitude: -25.4284, longitude: -49.2733)

    get "/"

    assert_select "p.last-seen", count: 0
  end
end
