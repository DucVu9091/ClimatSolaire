//
//  FavoritesStore.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  Liste des lieux favoris, persistée entre deux exécutions (UserDefaults + encodage JSON).
//  Classe @Observable : l'écran des favoris se met à jour tout seul quand la liste change.
//

import Foundation
import Observation

@Observable
final class FavoritesStore {

    // Les favoris, dans l'ordre d'ajout.
    private(set) var places: [Place] = []

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let storageKey = "favorites.v1"

    // `defaults` injectable pour les tests (UserDefaults(suiteName:)).
    // Utilisé par : AppState.
    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? .standard
        load()
    }

    // Le lieu est-il déjà en favori ? (même coordonnées arrondies, cf. Place.id)
    // Utilisé par : PlaceToolbar (étoile pleine/vide), FavoritesView.
    func contains(_ place: Place) -> Bool {
        places.contains { $0.id == place.id }
    }

    // Ajoute un favori (sans doublon) et sauvegarde.
    // Utilisé par : toggle, FavoritesView (« Ajouter le lieu actuel »).
    func add(_ place: Place) {
        guard !contains(place) else { return }
        places.append(place)
        save()
    }

    // Supprime un favori et sauvegarde.
    // Utilisé par : toggle, FavoritesView (balayage).
    func remove(_ place: Place) {
        places.removeAll { $0.id == place.id }
        save()
    }

    // Supprime les favoris aux positions données (geste « balayer pour supprimer » d'une List).
    /// Utilisé par : FavoritesView (.onDelete).
    func remove(atOffsets offsets: IndexSet) {
        for index in offsets.sorted(by: >) where places.indices.contains(index) {
            places.remove(at: index)
        }
        save()
    }

    // Ajoute si absent, retire si présent (bouton étoile).
    // Utilisé par : PlaceToolbar.
    func toggle(_ place: Place) {
        contains(place) ? remove(place) : add(place)
    }

    // Relit la liste depuis UserDefaults (au lancement).
    private func load() {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([Place].self, from: data) else { return }
        places = decoded
    }

    // Écrit la liste en JSON dans UserDefaults.
    private func save() {
        if let data = try? JSONEncoder().encode(places) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
