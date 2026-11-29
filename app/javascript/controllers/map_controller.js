import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  async connect() {
    if (!this.fix()) return

    const L = await import("leaflet")
    if (!this.element.isConnected) return

    const fix = this.fix()
    if (!fix) return

    this.map = L.map(this.element, {
      zoomControl: false,
      attributionControl: false,
      dragging: false,
      scrollWheelZoom: false,
      doubleClickZoom: false,
      touchZoom: false
    }).setView(fix, 15)

    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", { maxZoom: 19 }).addTo(this.map)
    this.pin = L.circleMarker(fix, { radius: 8, weight: 3, color: "#f0b429", fillColor: "#f0b429", fillOpacity: 1 }).addTo(this.map)
    this.observer = new MutationObserver(() => this.follow())
    this.observer.observe(this.element, { childList: true })

    if (this.input("latitude") && this.input("longitude")) {
      this.map.on("click", (event) => this.mark(L, event.latlng))
    }

    this.map.invalidateSize()
  }

  disconnect() {
    this.observer?.disconnect()
    this.map?.remove()

    if (this.pick) {
      const latitude = this.input("latitude")
      const longitude = this.input("longitude")
      if (latitude) latitude.value = ""
      if (longitude) longitude.value = ""
    }
  }

  follow() {
    const fix = this.fix()
    if (!fix) return

    this.pin.setLatLng(fix)
    if (!this.pick) this.map.panTo(fix)
  }

  mark(L, latlng) {
    this.input("latitude").value = latlng.lat.toFixed(6)
    this.input("longitude").value = latlng.lng.toFixed(6)

    this.pick ||= L.circleMarker(latlng, { radius: 7, weight: 3, color: "#efe7d6", fillColor: "#efe7d6", fillOpacity: 0.9 }).addTo(this.map)
    this.pick.setLatLng(latlng)
  }

  input(name) {
    return document.querySelector(`#stop_${name}`)
  }

  fix() {
    const node = this.element.querySelector("#hawker-fix[data-latitude]")
    return node ? [ Number(node.dataset.latitude), Number(node.dataset.longitude) ] : null
  }
}
