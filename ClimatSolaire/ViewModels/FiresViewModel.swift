//
//  FiresViewModel.swift
//  ClimatSolaire
//
//  ViewModel de la Fonctionnalité 4 (feux détectés par satellite, NASA FIRMS).
//

import Foundation
import Observation

@Observable
@MainActor
final class FiresViewModel {

    enum State {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    var state: State = .idle

    // Paramètres de recherche (par défaut : les 14 derniers jours)
    var startDate: Date = Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now
    var endDate: Date = .now
    var radiusKm: Double = FireDefaults.radiusKm
    var confidence: ConfidenceFilter = .all

    // Clé FIRMS
    var hasKey: Bool
    var keyInput = ""

    /// Toutes les détections reçues (avant filtre de confiance).
    private(set) var detections: [FireDetection] = []
    /// Zone interrogée (affichée en cadre sur la carte).
    private(set) var box: BoundingBox?

    @ObservationIgnored private var lastLoadedPlaceID: String?
    @ObservationIgnored private let service: FirmsService
    @ObservationIgnored private let keyStore: FirmsKeyStore

    /// Utilisé par : FiresView ; tests (service injecté).
    init(service: FirmsService? = nil, keyStore: FirmsKeyStore? = nil) {
        let store = keyStore ?? FirmsKeyStore()
        self.keyStore = store
        self.service = service ?? FirmsService(keyStore: store)
        self.hasKey = store.currentKey() != nil
    }

    /// Message si la période choisie est invalide (nil si tout va bien).
    /// Utilisé par : load, FiresView (désactive le bouton et affiche le message).
    var periodError: String? {
        if startDate > endDate { return "La date de début doit précéder la date de fin." }
        if endDate > Date.now.addingTimeInterval(86_400) { return "La date de fin ne peut pas être dans le futur." }
        let days = GeoCalc.dayCount(from: startDate, to: endDate)
        if days > FireDefaults.maxPeriodDays { return "Période limitée à \(FireDefaults.maxPeriodDays) jours (\(days) demandés)." }
        return nil
    }

    /// Charge seulement si le lieu a changé depuis le dernier chargement réussi
    /// (en revenant sur l'onglet, on garde les hypothèses modifiées par l'utilisateur).
    /// Utilisé par : FiresView (.task(id:)).
    func loadIfNeeded(place: Place) async {
        if case .loaded = state, lastLoadedPlaceID == place.id { return }
        await load(place: place)
    }

    /// Lance la recherche des détections autour du lieu sur la période.
    /// Utilisé par : FiresView (.task(id:) au changement de lieu, bouton « Rechercher », « Réessayer »).
    func load(place: Place) async {
        guard hasKey else { state = .failed(AppError.missingFirmsKey.errorDescription ?? ""); return }
        if let periodError { state = .failed(periodError); return }

        state = .loading
        let area = GeoCalc.boundingBox(latitude: place.latitude, longitude: place.longitude, radiusKm: radiusKm)
        box = area
        do {
            detections = try await service.fetchDetections(in: area, from: startDate, to: endDate)
            state = .loaded
            lastLoadedPlaceID = place.id
        } catch is CancellationError {
        } catch {
            if let appError = error as? AppError, case .invalidFirmsKey = appError {
                hasKey = false
            }
            state = .failed(AppError.userMessage(for: error))
        }
    }

    /// Détections après filtre de confiance.
    var filteredDetections: [FireDetection] {
        FireStats.filter(detections, minimum: confidence)
    }

    /// Chiffres clés (nombre, jour le plus actif, feu le plus intense, histogramme).
    /// Utilisé par : FiresView.
    var summary: FireSummary {
        FireStats.summarize(filteredDetections)
    }

    /// Détections dessinées sur la carte : au plus `maxMarkersOnMap`, les plus intenses d'abord
    /// (des milliers de marqueurs ralentiraient la carte).
    /// Utilisé par : FiresView (MapCircle).
    var mapDetections: [FireDetection] {
        let filtered = filteredDetections
        guard filtered.count > FireDefaults.maxMarkersOnMap else { return filtered }
        return Array(filtered.sorted { $0.frp > $1.frp }.prefix(FireDefaults.maxMarkersOnMap))
    }

    /// Préremplit la période sur l'été 2026 (21 juin → 22 septembre), utile pour la démo.
    /// Utilisé par : FiresView (bouton « Été 2026 »).
    func selectSummer2026() {
        var components = DateComponents(year: 2026, month: 6, day: 21)
        startDate = Calendar.current.date(from: components) ?? startDate
        components = DateComponents(year: 2026, month: 9, day: 22)
        endDate = Calendar.current.date(from: components) ?? endDate
    }

    /// Enregistre la clé saisie dans le trousseau.
    /// Utilisé par : FiresView (champ « MAP_KEY »).
    func saveKey() {
        let key = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        keyStore.save(key)
        keyInput = ""
        hasKey = true
        state = .idle
    }

    /// Oublie la clé enregistrée (pour en saisir une autre).
    /// Utilisé par : FiresView (bouton « Changer de clé »).
    func forgetKey() {
        keyStore.delete()
        hasKey = keyStore.currentKey() != nil
    }
}
