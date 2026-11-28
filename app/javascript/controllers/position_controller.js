import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    if (!navigator.geolocation) return

    this.watch = navigator.geolocation.watchPosition(
      (fix) => this.report(fix.coords),
      () => {},
      { enableHighAccuracy: true, maximumAge: 10000, timeout: 30000 }
    )
  }

  disconnect() {
    if (this.watch) navigator.geolocation.clearWatch(this.watch)
  }

  report({ latitude, longitude }) {
    document.dispatchEvent(new CustomEvent("hawker:position", { detail: { latitude, longitude } }))

    fetch("/positions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content
      },
      body: JSON.stringify({ position: { latitude, longitude } })
    })
  }
}
