ENV["RAILS_ENV"] ||= "test"
ENV["HAWKER_USERNAME"] ||= "hawker"
ENV["HAWKER_PASSWORD"] ||= "secret"
require_relative "../config/environment"
require "rails/test_help"

class ActiveSupport::TestCase
  setup { profile.update!(availability: "offline", broadcasting: false) }

  def with_stub(owner, name, value)
    original = owner.method(name)
    owner.define_singleton_method(name) { |*args| value.respond_to?(:call) ? value.call(*args) : value }
    yield
  ensure
    owner.define_singleton_method(name, original)
  end

  def profile
    HawkerProfile.instance
  end

  def hawker_auth(user: ENV["HAWKER_USERNAME"], password: ENV["HAWKER_PASSWORD"])
    { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(user, password) }
  end
end
