class PinStopJob < ApplicationJob
  def perform(stop)
    return if stop.latitude

    coordinates = Geocode.coordinates(stop.address, near: HawkerProfile.instance.last_position)
    return unless coordinates

    stop.update!(latitude: coordinates[0], longitude: coordinates[1])
  end
end
