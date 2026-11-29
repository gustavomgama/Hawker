require "json"
require "net/http"

class Geocode
  ENDPOINT = "https://nominatim.openstreetmap.org/search"
  SPAN = 0.15

  def self.coordinates(address, near: nil)
    hit = JSON.parse(body(address, near)).first
    return unless hit

    [ hit["lat"].to_f, hit["lon"].to_f ]
  rescue StandardError
    nil
  end

  def self.body(address, near)
    uri = URI(ENDPOINT)
    uri.query = URI.encode_www_form(query(address, near))
    request = Net::HTTP::Get.new(uri)
    request["User-Agent"] = "Hawker/1.0 (single-hawker delivery app)"
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 4) { |http| http.request(request) }
    response.body if response.code == "200"
  end

  def self.query(address, near)
    query = { q: address, format: "json", limit: 1 }
    query.merge!(viewbox: box(near), bounded: 1) if near
    query
  end

  def self.box(near)
    [ near.longitude - SPAN, near.latitude + SPAN, near.longitude + SPAN, near.latitude - SPAN ].join(",")
  end
end
