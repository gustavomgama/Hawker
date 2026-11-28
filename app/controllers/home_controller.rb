class HomeController < ApplicationController
  def index
    @profile = HawkerProfile.instance
    @last_position = @profile.last_position
    @stop = Stop.find_by(id: cookies.signed[:stop_id])
  end
end
