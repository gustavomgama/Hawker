import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { here: Array, stops: Array, requests: Array }

  async connect() {
    if (!this.stopsValue.length && !this.requestsValue.length) return

    const here = this.hereValue.length === 2 ? [ this.hereValue ] : []
    const route = [ ...here, ...this.stopsValue ]
    const points = [ ...route, ...this.requestsValue ]

    const L = await import("leaflet")
    this.map = L.map(this.element, {
      zoomControl: false,
      attributionControl: false,
      dragging: false,
      scrollWheelZoom: false,
      doubleClickZoom: false,
      touchZoom: false
    })

    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", { maxZoom: 19 }).addTo(this.map)

    here.forEach((point) => L.circleMarker(point, { radius: 7, weight: 3, color: "#f0b429", fillColor: "#f0b429", fillOpacity: 1 }).addTo(this.map))
    this.stopsValue.forEach((point) => L.circleMarker(point, { radius: 6, weight: 2, color: "#efe7d6", fillColor: "#efe7d6", fillOpacity: 0.9 }).addTo(this.map))
    this.requestsValue.forEach((point) => L.circleMarker(point, { radius: 6, weight: 2, color: "#f0b429", dashArray: "3 3", fillOpacity: 0 }).addTo(this.map))

    if (route.length > 1) {
      L.polyline(route, { color: "#f0b429", weight: 2, opacity: 0.5, dashArray: "6 6" }).addTo(this.map)
    }

    this.map.fitBounds(points, { padding: [ 24, 24 ], maxZoom: 15 })
    this.map.invalidateSize()
  }

  disconnect() {
    this.map?.remove()
  }
}
