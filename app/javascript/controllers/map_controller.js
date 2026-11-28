import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  async connect() {
    const fix = this.fix()
    if (!fix) return

    const L = await import("leaflet")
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
    this.map.invalidateSize()
  }

  disconnect() {
    this.observer?.disconnect()
    this.map?.remove()
  }

  follow() {
    const fix = this.fix()
    if (!fix) return

    this.pin.setLatLng(fix)
    this.map.panTo(fix)
  }

  fix() {
    const node = this.element.querySelector("#hawker-fix[data-latitude]")
    return node ? [ Number(node.dataset.latitude), Number(node.dataset.longitude) ] : null
  }
}
