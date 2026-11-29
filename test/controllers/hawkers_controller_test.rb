require "test_helper"

class HawkersControllerTest < ActionDispatch::IntegrationTest
  test "the screen offers to start working while idle" do
    get hawker_path, headers: hawker_auth

    assert_response :success
    assert_select "h1", "You are not working"
    assert_select "input[name=?][value=?]", "state", "working"
    assert_select "input[name=?][value=?]", "state", "stopped", count: 0
    assert_select "input[name=?][value=?]", "state", "paused", count: 0
  end

  test "the screen offers to stop working and to pause while working" do
    profile.go_online!

    get hawker_path, headers: hawker_auth

    assert_select "h1", "You are working"
    assert_select "input[name=?][value=?]", "state", "stopped"
    assert_select "input[name=?][value=?]", "state", "paused"
  end

  test "the working screen announces workspace changes inside a live region that survives the swap" do
    profile.go_online!

    get hawker_path, headers: hawker_auth

    assert_select "div[aria-live=polite] #workspace"
  end

  test "the working screen listens for requests and for the day ending elsewhere" do
    profile.go_online!

    get hawker_path, headers: hawker_auth

    assert_select "turbo-cable-stream-source", count: 2
  end

  test "the idle screen listens only for the day starting elsewhere" do
    get hawker_path, headers: hawker_auth

    assert_select "turbo-cable-stream-source", count: 1
    assert_select "#workspace", count: 0
  end

  test "going online from the screen starts working and broadcasting" do
    patch hawker_path, params: { state: "working" }, headers: hawker_auth

    assert_redirected_to hawker_path
    assert profile.working?
    assert profile.broadcasting?
  end

  test "stopping work voids the requests waiting for the hawker" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A 10")

    patch hawker_path, params: { state: "stopped" }, headers: hawker_auth

    assert_not profile.working?
    assert_empty Stop.requested
  end

  test "pausing stops broadcasting without ending the working day" do
    profile.go_online!

    patch hawker_path, params: { state: "paused" }, headers: hawker_auth

    assert profile.working?
    assert_not profile.broadcasting?

    patch hawker_path, params: { state: "broadcasting" }, headers: hawker_auth

    assert profile.broadcasting?
  end

  test "the screen lists the requests waiting for an answer and nothing else" do
    profile.go_online!
    waiting = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    taken = Stop.request!(customer_name: "Bo", address: "Rua B 20")
    taken.accept!

    get hawker_path, headers: hawker_auth

    assert_select "#stop_#{waiting.id}" do
      assert_select "p", /Ana/
      assert_select "p", /Rua A 10/
      assert_select "input[name=?][value=?]", "state", "accepted"
      assert_select "input[name=?][value=?]", "state", "declined"
    end
    assert_select "#stop_#{taken.id}", count: 0
  end

  test "nothing is waiting to be answered while the hawker is not working" do
    get hawker_path, headers: hawker_auth

    assert_select "ul.requests", count: 0
  end

  test "the screen lists the route in sequence order with the counts" do
    profile.go_online!
    early = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    late = Stop.request!(customer_name: "Bo", address: "Rua B 20")
    late.accept!
    early.accept!
    Stop.request!(customer_name: "Caio", address: "Rua C 30")

    get hawker_path, headers: hawker_auth

    assert_select "#workspace p.counts", "1 waiting · 2 on the route"
    assert_select "#workspace ol.route li", count: 2
    assert_select "#workspace ol.route li:nth-child(1)", /Rua B 20/
    assert_select "#workspace ol.route li:nth-child(2)", /Rua A 10/
  end

  test "a route stop says how long until the hawker reaches it" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    ana = Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01)
    ana.accept!
    bo = Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0, longitude: 0.03)
    bo.accept!

    get hawker_path, headers: hawker_auth

    assert_select "#route_stop_#{ana.id} span[data-eta='#{ana.id}']", text: "10"
    assert_select "#route_stop_#{bo.id} span[data-eta='#{bo.id}']", text: "20"
    assert_select "div[data-controller=route-map]" do |maps|
      assert_equal "[#{ana.id},#{bo.id}]", maps.first["data-route-map-ids-value"]
    end
  end

  test "a route stop without a pin says nothing about time" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    pinned = Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01)
    unpinned = Stop.request!(customer_name: "Bo", address: "Rua B")
    pinned.accept!
    unpinned.accept!

    get hawker_path, headers: hawker_auth

    assert_select "#route_stop_#{pinned.id} span[data-eta]", text: "10"
    assert_select "#route_stop_#{unpinned.id} span[data-eta]", count: 0
  end

  test "a waiting request says what accepting it adds to the route" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01).accept!
    Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0, longitude: 0.03).accept!
    Stop.request!(customer_name: "Bia", address: "Rua C", latitude: 0.01, longitude: 0.02)

    get hawker_path, headers: hawker_auth

    assert_select "#workspace ul.requests li", text: /adds 1\.0 km/
  end

  test "a waiting request says nothing about its cost without a position to measure from" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0.01, longitude: 0.005)

    get hawker_path, headers: hawker_auth

    assert_select "#workspace ul.requests li p", text: /adds/, count: 0
  end

  test "everything starts empty on the route" do
    profile.go_online!

    get hawker_path, headers: hawker_auth

    assert_select "#workspace p.counts", "0 waiting · 0 on the route"
    assert_select "#workspace ol.route", count: 0
  end

  test "the route is drawn on a map from the hawker to every pinned stop" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.27)
    Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: -25.44, longitude: -49.28).accept!

    get hawker_path, headers: hawker_auth

    assert_select "div[data-controller=route-map]" do |maps|
      assert_equal "[-25.4289,-49.27]", maps.first["data-route-map-here-value"]
      assert_equal "[[-25.44,-49.28]]", maps.first["data-route-map-stops-value"]
      assert_equal "[1]", maps.first["data-route-map-numbers-value"]
    end
  end

  test "a route dot carries the number the list gives that stop" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A 10").accept!
    Stop.request!(customer_name: "Bo", address: "Rua B 20", latitude: -25.44, longitude: -49.28).accept!

    get hawker_path, headers: hawker_auth

    assert_select "div[data-controller=route-map]" do |maps|
      assert_equal "[[-25.44,-49.28]]", maps.first["data-route-map-stops-value"]
      assert_equal "[2]", maps.first["data-route-map-numbers-value"]
    end
  end

  test "the map shows where a waiting request is before it is accepted" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.27)
    Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: -25.44, longitude: -49.28)

    get hawker_path, headers: hawker_auth

    assert_select "div[data-controller=route-map]" do |maps|
      assert_equal "[[-25.44,-49.28]]", maps.first["data-route-map-requests-value"]
      assert_equal "[]", maps.first["data-route-map-stops-value"]
    end
  end

  test "the map draws the legs every waiting request would add" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01).accept!
    request = Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0.02, longitude: 0.01)

    get hawker_path, headers: hawker_auth

    assert_select "div[data-controller=route-map]" do |maps|
      proposals = JSON.parse(maps.first["data-route-map-proposals-value"])

      assert_equal [ { "id" => request.id, "points" => [ [ 0.0, 0.01 ], [ 0.02, 0.01 ] ] } ], proposals
    end
    assert_select "span[data-detour='#{request.id}']", text: "2.3"
  end

  test "the map shows the hawker alone when no stop on it has a pin" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.27)
    Stop.request!(customer_name: "Ana", address: "Rua A 10").accept!

    get hawker_path, headers: hawker_auth

    assert_select "div[data-controller=route-map]" do |maps|
      assert_equal "[-25.4289,-49.27]", maps.first["data-route-map-here-value"]
      assert_equal "[]", maps.first["data-route-map-stops-value"]
    end
    assert_select "#workspace p.hint", "1 stop has no pin"
  end

  test "the pin hint counts every stop on the screen without one" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.27)
    Stop.request!(customer_name: "Ana", address: "Rua A 10").accept!
    Stop.request!(customer_name: "Bo", address: "Rua B 20")
    Stop.request!(customer_name: "Bia", address: "Rua C 30", latitude: -25.44, longitude: -49.28)

    get hawker_path, headers: hawker_auth

    assert_select "#workspace p.hint", "2 stops have no pin"
  end

  test "every pinned stop leaves nothing to say about pins" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: -25.44, longitude: -49.28).accept!

    get hawker_path, headers: hawker_auth

    assert_select "#workspace p.hint", count: 0
  end

  test "the map stays away when neither the hawker nor a stop has a pin" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A 10").accept!

    get hawker_path, headers: hawker_auth

    assert_select "div[data-controller=route-map]", count: 0
  end

  test "an accepted stop offers arrival and an arrived stop offers fulfilment" do
    profile.go_online!
    accepted = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    accepted.accept!
    arrived = Stop.request!(customer_name: "Bo", address: "Rua B 20")
    arrived.accept!
    arrived.arrive!

    get hawker_path, headers: hawker_auth

    assert_select "#route_stop_#{accepted.id}" do
      assert_select "input[name=?][value=?]", "state", "arrived"
      assert_select "input[name=?][value=?]", "state", "fulfilled", count: 0
    end
    assert_select "#route_stop_#{arrived.id}" do
      assert_select "input[name=?][value=?]", "state", "fulfilled"
      assert_select "input[name=?][value=?]", "state", "arrived", count: 0
    end
  end

  test "repeated request buttons say which stop they answer" do
    profile.go_online!
    ana = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    bo = Stop.request!(customer_name: "Bo", address: "Rua B 20")

    get hawker_path, headers: hawker_auth

    assert_select "#stop_#{ana.id} input[aria-label=?]", "Accept the request at Rua A 10"
    assert_select "#stop_#{bo.id} input[aria-label=?]", "Decline the request at Rua B 20"
  end

  test "repeated route buttons say which stop they serve" do
    profile.go_online!
    ana = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    ana.accept!
    bo = Stop.request!(customer_name: "Bo", address: "Rua B 20")
    bo.accept!
    bo.arrive!

    get hawker_path, headers: hawker_auth

    assert_select "#route_stop_#{ana.id} input[aria-label=?]", "Arrive at Rua A 10"
    assert_select "#route_stop_#{bo.id} input[aria-label=?]", "Fulfill the stop at Rua B 20"
  end

  test "the working screen reports its own position only while broadcasting" do
    profile.go_online!

    get hawker_path, headers: hawker_auth

    assert_select "main[data-controller=position]"

    profile.pause!

    get hawker_path, headers: hawker_auth

    assert_select "main[data-controller=position]", count: 0
  end

  test "an unknown state changes nothing" do
    profile.go_online!

    patch hawker_path, params: { state: "closed" }, headers: hawker_auth

    assert_response :bad_request
    assert profile.working?
    assert profile.broadcasting?
  end

  test "the desk asks for credentials" do
    get hawker_path

    assert_response :unauthorized
    assert_match(/Basic/, response.headers["WWW-Authenticate"])
  end

  test "wrong credentials do not reach the desk" do
    get hawker_path, headers: hawker_auth(password: "guess")

    assert_response :unauthorized
  end

  test "the deciding state cannot be changed without credentials" do
    patch hawker_path, params: { state: "working" }

    assert_response :unauthorized
    assert_not profile.working?
  end

  test "the right credentials reach the desk and can use it" do
    get hawker_path, headers: hawker_auth

    assert_response :success
    assert_select "h1", "You are not working"

    patch hawker_path, params: { state: "working" }, headers: hawker_auth

    assert_redirected_to hawker_path
    assert profile.working?
  end
end
