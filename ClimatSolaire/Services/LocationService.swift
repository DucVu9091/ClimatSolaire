//
//  LocationService.swift
//  ClimatSolaire
//
//  Created by tplocal on 09/12/2026.
//
//  Position de l'appareil avec Core Location (choix du lieu par défaut, si l'utilisateur l'autorise).
//  ⚠️ Info.plist : ajouter NSLocationWhenInUseUsageDescription (texte expliquant pourquoi).
//  Le refus est géré : AppError.locationDenied → message clair, l'utilisateur choisit à la main.
//
//  CLLocationManager fonctionne avec un « délégué » (callbacks) ; on le transforme en une seule
//  fonction async grâce à une CheckedContinuation.
//

import CoreLocation
import Foundation

final class LocationService: NSObject, CLLocationManagerDelegate {

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer   // la ville suffit, économise la batterie
    }

    /// Demande l'autorisation si besoin, puis renvoie UNE position.
    /// Utilisé par : PlaceSearchViewModel.useCurrentLocation (bouton « Ma position »).
    func currentCoordinate() async throws -> CLLocationCoordinate2D {
        switch manager.authorizationStatus {
        case .denied, .restricted:
            throw AppError.locationDenied
        default:
            break
        }
        // Si une demande précédente attend encore, on l'annule proprement.
        continuation?.resume(throwing: AppError.locationUnavailable)
        continuation = nil

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()   // la suite arrive dans handleAuthorization
            } else {
                manager.requestLocation()
            }
        }
    }

    // MARK: - Délégué Core Location
    // Les méthodes du délégué sont `nonisolated` (exigé par le protocole) ; on revient sur le
    // MainActor avec Task { @MainActor in … } avant de toucher aux propriétés de la classe.

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.handleAuthorization(status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        let latitude = coordinate.latitude
        let longitude = coordinate.longitude
        Task { @MainActor in
            self.finish(.success(CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(.failure(AppError.locationUnavailable)) }
    }

    /// Après la réponse de l'utilisateur à la demande d'autorisation.
    private func handleAuthorization(_ status: CLAuthorizationStatus) {
        guard continuation != nil else { return }
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            finish(.failure(AppError.locationDenied))
        default:
            break   // .notDetermined : on attend encore la réponse
        }
    }

    /// Termine l'attente (une seule fois).
    private func finish(_ result: Result<CLLocationCoordinate2D, Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }
}
