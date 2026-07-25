import CoreLocation
import Foundation
import OSLog

// MARK: - Detected Location

/// A country/currency pair from GPS detection, published as a single unit.
///
/// `LocationService` used to expose `detectedCountryCode` and
/// `detectedCurrencyCode` as two separate properties. Callers had to trust
/// that both were assigned together and in the right order; a future edit
/// to the assignment order could silently split them. Combining them the
/// same way `CurrencyPair` combines `from`/`to` removes that risk: there is
/// no window in which one is set and the other isn't.
struct DetectedLocation: Equatable {
    let countryCode: String
    let currencyCode: String
}

// MARK: - Protocol

@MainActor
protocol LocationServiceProtocol: AnyObject {
    var detectedLocation: DetectedLocation? { get }
    var isDetecting: Bool { get }
    var permissionStatus: CLAuthorizationStatus { get }
    func requestLocationDetection()
}

// MARK: - LocationService

@MainActor
@Observable
final class LocationService: NSObject, LocationServiceProtocol {

    // MARK: - Published State

    private(set) var detectedLocation: DetectedLocation?
    private(set) var isDetecting = false
    private(set) var permissionStatus: CLAuthorizationStatus = .notDetermined

    // MARK: - Private

    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private let logger = Logger.location

    // MARK: - Init

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
        permissionStatus = locationManager.authorizationStatus
    }

    // MARK: - Public

    func requestLocationDetection() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            startDetection()
        case .denied, .restricted:
            logger.warning("Location permission denied or restricted")
        @unknown default:
            break
        }
    }

    // MARK: - Private Helpers

    private func startDetection() {
        guard !isDetecting else { return }
        isDetecting = true
        locationManager.requestLocation()
    }

    private func reverseGeocode(_ location: CLLocation) {
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            Task { @MainActor in
                guard let self else { return }
                self.isDetecting = false

                if let error {
                    self.logger.error("Geocode failed: \(error.localizedDescription)")
                    return
                }

                guard let countryCode = placemarks?.first?.isoCountryCode else {
                    self.logger.warning("No country code from geocode result")
                    return
                }

                // Both codes must be known before either is published — a
                // country outside our currency map assigns neither, rather
                // than leaving `detectedLocation` half-populated.
                guard Locale.allCountryCodes.contains(countryCode) else {
                    self.logger.warning("No currency code for country: \(countryCode)")
                    return
                }
                let currency = Locale.currencyCode(forRegionCode: countryCode)
                self.detectedLocation = DetectedLocation(countryCode: countryCode, currencyCode: currency)
                self.logger.info("Detected country: \(countryCode), currency: \(currency)")
            }
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationService: CLLocationManagerDelegate {

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            permissionStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse ||
               manager.authorizationStatus == .authorizedAlways {
                startDetection()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            reverseGeocode(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            isDetecting = false
            logger.error("Location update failed: \(error.localizedDescription)")
        }
    }
}
