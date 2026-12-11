import CoreLocation

@MainActor
final class LocationService: NSObject, ObservableObject {
    enum State: Equatable {
        case idle
        case requesting
        case authorized
        case denied
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var coordinate: CLLocationCoordinate2D?

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D?, Never>?
    private var timeoutTask: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var authorizationStatus: CLAuthorizationStatus {
        manager.authorizationStatus
    }

    func requestLocation() async -> CLLocationCoordinate2D? {
        switch manager.authorizationStatus {
        case .notDetermined:
            state = .requesting
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            state = .requesting
            manager.requestLocation()
        case .denied, .restricted:
            state = .denied
            return nil
        @unknown default:
            state = .failed("定位暂不可用")
            return nil
        }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            timeoutTask?.cancel()
            timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                guard !Task.isCancelled else { return }
                self?.finish(nil)
            }
        }
    }

    func displayName(for coordinate: CLLocationCoordinate2D) async -> String {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        do {
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(
                location,
                preferredLocale: Locale(identifier: "zh_CN")
            )
            guard let placemark = placemarks.first else { return "当前位置" }

            let city = placemark.locality
                ?? placemark.administrativeArea
                ?? placemark.subAdministrativeArea
                ?? "当前位置"

            if let district = placemark.subLocality,
               !district.isEmpty,
               district != city {
                return "\(city) · \(district)"
            }
            return city
        } catch {
            return "当前位置"
        }
    }

    private func finish(_ coordinate: CLLocationCoordinate2D?) {
        timeoutTask?.cancel()
        timeoutTask = nil

        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: coordinate)
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus

        Task { @MainActor [weak self] in
            guard let self else { return }

            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                self.state = .requesting
                self.manager.requestLocation()
            case .denied, .restricted:
                self.state = .denied
                self.finish(nil)
            case .notDetermined:
                break
            @unknown default:
                self.state = .failed("定位暂不可用")
                self.finish(nil)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.coordinate = coordinate
            self.state = .authorized
            self.finish(coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            guard let self else { return }

            if let error = error as? CLError, error.code == .denied {
                self.state = .denied
            } else {
                self.state = .failed("定位失败")
            }
            self.finish(nil)
        }
    }
}
