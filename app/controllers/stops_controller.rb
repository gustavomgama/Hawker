class StopsController < ApplicationController
  before_action :authenticate_hawker, only: :update

  def create
    attributes = params.require(:stop).permit(:customer_name, :address, :latitude, :longitude)

    stop = Stop.request!(
      customer_name: attributes[:customer_name],
      address: attributes[:address],
      latitude: attributes[:latitude],
      longitude: attributes[:longitude]
    )
    cookies.signed[:stop_id] = stop.id

    redirect_to root_path
  rescue Stop::Unavailable
    redirect_to root_path, alert: "Your hawker is not working, so nothing was sent."
  rescue ActiveRecord::RecordInvalid
    redirect_to root_path, alert: "Your request needs a name and an address."
  end

  def update
    stop = Stop.find(params[:id])

    case params[:state]
    when "accepted" then stop.accept!
    when "declined" then stop.decline!
    when "arrived" then stop.arrive!
    when "fulfilled" then stop.fulfill!
    else return head :bad_request
    end

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "workspace",
          partial: "hawkers/workspace",
          locals: Stop.workspace_locals
        )
      end
      format.html { redirect_to hawker_path }
    end
  rescue Stop::InvalidTransition
    head :conflict
  end
end
