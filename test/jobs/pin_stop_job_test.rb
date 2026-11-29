require "test_helper"

class PinStopJobTest < ActiveJob::TestCase
  test "the job fills a pinless stop from its address" do
    stop = pinless_stop

    with_stub(Geocode, :coordinates, [ -25.4243, -49.2740 ]) do
      PinStopJob.perform_now(stop)
    end

    assert_in_delta(-25.4243, stop.reload.latitude)
    assert_in_delta(-49.2740, stop.longitude)
  end

  test "the job leaves a pinned stop alone" do
    stop = Stop.create!(customer: Customer.create!(name: "Ana"), address: "Rua Trajano Reis, 336", latitude: -25.43, longitude: -49.27)

    with_stub(Geocode, :coordinates, ->(*) { raise "looked up a stop that already had a pin" }) do
      PinStopJob.perform_now(stop)
    end

    assert_in_delta(-25.43, stop.reload.latitude)
  end

  test "a failed lookup leaves the stop pinless" do
    stop = pinless_stop

    with_stub(Geocode, :coordinates, nil) do
      PinStopJob.perform_now(stop)
    end

    assert_nil stop.reload.latitude
  end

  private

  def pinless_stop
    Stop.create!(customer: Customer.create!(name: "Ana"), address: "Rua Trajano Reis, 336")
  end
end
