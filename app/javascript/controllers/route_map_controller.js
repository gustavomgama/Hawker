import { Controller } from "@hotwired/stimulus"

const LINE = { color: "#f0b429", weight: 2, opacity: 0.5, dashArray: "6 6" }
const PROPOSAL = { color: "#f0b429", weight: 1, opacity: 0.3, dashArray: "2 6" }
const KM_PER_DEGREE = 111
const PACE_KM_PER_HOUR = 10

export default class extends Controller {
  static values = { here: Array, stops: Array, numbers: Array, ids: Array, requests: Array, proposals: Array }

  async connect() {
    if (!this.stopsValue.length && !this.requestsValue.length && !this.hereValue.length) return

    const L = await import("leaflet")
    if (!this.element.isConnected) return

    this.L = L
    this.map = L.map(this.element, {
      zoomControl: false,
      attributionControl: false,
      dragging: false,
      scrollWheelZoom: false,
      doubleClickZoom: false,
      touchZoom: false
    })

    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", { maxZoom: 19 }).addTo(this.map)

    this.here = this.hereValue.length === 2 ? this.hereValue : null
    if (this.here) this.hereMarker = this.mark(this.here)
    this.stopsValue.forEach((point, index) => this.dot(point, this.numbersValue[index]))
    this.requestsValue.forEach((point) => this.ring(point))
    this.proposals = this.proposalsValue.map(({ id, points }) => ({ id, points, line: L.polyline(points, PROPOSAL).addTo(this.map) }))

    const route = this.route()
    if (route.length > 1) this.polyline = L.polyline(route, LINE).addTo(this.map)

    this.frame()
    this.map.invalidateSize()

    this.onFix = (event) => this.follow(event.detail)
    document.addEventListener("hawker:position", this.onFix)
  }

  disconnect() {
    if (this.onFix) document.removeEventListener("hawker:position", this.onFix)
    this.map?.remove()
  }

  follow({ latitude, longitude }) {
    if (!this.map) return

    const previous = this.here
    this.here = [ latitude, longitude ]
    if (this.hereMarker) this.hereMarker.setLatLng(this.here)
    else this.hereMarker = this.mark(this.here)

    const route = this.route()
    if (this.polyline) this.polyline.setLatLngs(route)
    else if (route.length > 1) this.polyline = this.L.polyline(route, LINE).addTo(this.map)

    this.rebase(previous)
    this.write()

    if (!this.view?.contains(this.here)) this.frame()
  }

  write() {
    this.proposals.forEach(({ id, points }) => {
      const node = this.element.closest("#workspace")?.querySelector(`[data-detour="${id}"]`)
      if (node) node.textContent = this.detour(points)
    })

    this.writeEtas()
  }

  writeEtas() {
    if (!this.here) return

    let km = 0
    let previous = this.here
    this.stopsValue.forEach((point, index) => {
      km += this.between(previous, point)
      previous = point
      const node = this.element.closest("#workspace")?.querySelector(`[data-eta="${this.idsValue[index]}"]`)
      if (node) node.textContent = this.minutes(km)
    })
  }

  minutes(km) {
    return Math.max(Math.ceil(km / PACE_KM_PER_HOUR * 12) * 5, 5)
  }

  detour([ before, request, after ]) {
    const extra = after
      ? this.between(before, request) + this.between(request, after) - this.between(before, after)
      : this.between(before, request)

    return (Math.ceil(extra * 10) / 10).toFixed(1)
  }

  between([ fromLat, fromLong ], [ toLat, toLong ]) {
    const across = (toLong - fromLong) * Math.cos(fromLat * Math.PI / 180)
    const along = toLat - fromLat

    return Math.sqrt(across * across + along * along) * KM_PER_DEGREE
  }

  rebase(previous) {
    if (!previous) return

    this.proposals.forEach(({ points, line }) => {
      let moved = false
      points.forEach((point, index) => {
        if (this.near(point, previous)) {
          points[index] = this.here
          moved = true
        }
      })
      if (moved) line.setLatLngs(points)
    })
  }

  near(a, b) {
    return Math.abs(a[0] - b[0]) < 1e-6 && Math.abs(a[1] - b[1]) < 1e-6
  }

  route() {
    return this.here ? [ this.here, ...this.stopsValue ] : [ ...this.stopsValue ]
  }

  frame() {
    this.map.fitBounds([ ...this.route(), ...this.requestsValue ], { padding: [ 24, 24 ], maxZoom: 15 })
    this.view = this.map.getBounds()
  }

  mark(point) {
    return this.L.circleMarker(point, { radius: 7, weight: 3, color: "#f0b429", fillColor: "#f0b429", fillOpacity: 1 }).addTo(this.map)
  }

  dot(point, number) {
    const icon = this.L.divIcon({ className: "route-dot", html: `${number}`, iconSize: [ 22, 22 ], iconAnchor: [ 11, 11 ] })
    return this.L.marker(point, { icon }).addTo(this.map)
  }

  ring(point) {
    return this.L.circleMarker(point, { radius: 6, weight: 2, color: "#f0b429", dashArray: "3 3", fillOpacity: 0 }).addTo(this.map)
  }
}
