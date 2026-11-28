require "test_helper"

class PrunePositionsJobTest < ActiveJob::TestCase
  test "the job deletes the positions recorded before the cutoff" do
    Position.create!(latitude: 1, longitude: 2, created_at: 5.minutes.ago)
    Position.create!(latitude: 3, longitude: 4, created_at: 4.minutes.ago)

    PrunePositionsJob.perform_now(Time.current)

    assert_empty Position.all
  end

  test "the job keeps a position recorded after the hawker went offline" do
    profile.go_online!
    cutoff = Time.current
    profile.go_offline!

    fresh = Position.create!(latitude: 1, longitude: 2)

    PrunePositionsJob.perform_now(cutoff)

    assert_equal [ fresh.id ], Position.ids
  end
end
