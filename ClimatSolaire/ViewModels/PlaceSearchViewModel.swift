//
//  PlaceSearchViewModel.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  ViewModel du choix du lieu : recherche texte (Nominatim), appui long sur la carte, position GPS.
//  Il ne modifie pas AppState lui-même : il RENVOIE un Place, et la vue l'enregistre.
//

import Foundation
import Observation
import CoreLocation

@Observable
@MainActor
final class PlaceSearchViewModel {

    var query = ""
    private(set) var results: [NominatimPlace] = []
    private(set) var isBusy = false
    private(set) var message: String?

    @ObservationIgnored private let geocoder: NominatimService
    @ObservationIgnored private let location: LocationService

    /// Utilisé par : PlacePickerView ; tests (service injecté).
    init(geocoder: NominatimService? = nil, location: LocationService? = nil) {
        self.geocoder = geocoder ?? NominatimService()
        self.location = location ?? LocationService()
    }

    /// Recherche le texte saisi (appelé à la validation, PAS à chaque frappe : politique Nominatim).
    /// Utilisé par : PlacePickerView (.onSubmit et bouton loupe).
    func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isBusy = true
        message = nil
        defer { isBusy = false }
        do {
            results = try await geocoder.search(text)
            if results.isEmpty { message = "Aucun lieu trouvé pour « \(text) »." }
        } catch {
            results = []
            message = AppError.userMessage(for: error)
        }
    }

    /// Transforme un point touché sur la carte en Place (nom obtenu par géocodage inverse ;
    /// si Nominatim échoue, on garde les coordonnées comme nom).
    /// Utilisé par : PlacePickerView (appui long).
    func place(atLatitude latitude: Double, longitude: Double) async -> Place {
        isBusy = true
        defer { isBusy = false }
        let fallbackName = String(format: "Point %.3f, %.3f", latitude, longitude)
        let name = (try? await geocoder.reverse(lat: latitude, lon: longitude))?.place?.name ?? fallbackName
        return Place(name: name, latitude: latitude, longitude: longitude)
    }

    /// Position actuelle de l'appareil → Place (nil + message si refus ou erreur).
    /// Utilisé par : PlacePickerView (bouton « Ma position »).
    func currentLocationPlace() async -> Place? {
        isBusy = true
        message = nil
        defer { isBusy = false }
        do {
            let coordinate = try await location.currentCoordinate()
            let name = (try? await geocoder.reverse(lat: coordinate.latitude, lon: coordinate.longitude))?.place?.name
            return Place(name: name ?? "Ma position", latitude: coordinate.latitude, longitude: coordinate.longitude)
        } catch {
            message = AppError.userMessage(for: error)
            return nil
        }
    }
}
