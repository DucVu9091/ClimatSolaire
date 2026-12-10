//
//  AppState.swift
//  ClimatSolaire
//
//  Created by tplocal on 07/12/2026.
//

import Foundation
import Observation

@Observable
final class AppState {
    /// Lieu choisi (nil tant que l'utilisateur n'a rien choisi → message d'invitation).
    /// Sauvegardé pour être retrouvé au prochain lancement.
    /// Utilisé par : toutes les vues des fonctionnalités (.task(id:) recharge quand il change).
    var selectedPlace: Place? {
        didSet { saveSelectedPlace() }
    }
    /// Puissance crête choisie dans l'onglet Production, réutilisée par l'onglet Rentabilité.
    /// Utilisé par : SolarView (modification), PaybackView (lecture).
    var peakPowerKWc: Double = SolarDefaults.peakPowerKWc
    let favorites: FavoritesStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let placeKey = "selectedPlace.v1"
    
    init(defaults: UserDefaults? = nil, favorites: FavoritesStore? = nil) {
        let store = defaults ?? .standard
        self.defaults = store
        self.favorites = favorites ?? FavoritesStore(defaults: store)
        if let data = store.data(forKey: placeKey),
           let place = try? JSONDecoder().decode(Place.self, from: data) {
            self.selectedPlace = place
        }
    }
    
    /// Enregistre (ou efface) le dernier lieu choisi.
    private func saveSelectedPlace() {
        if let selectedPlace, let data = try? JSONEncoder().encode(selectedPlace) {
            defaults.set(data, forKey: placeKey)
        } else {
            defaults.removeObject(forKey: placeKey)
        }
    }
}
