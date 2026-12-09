//
//  WarmingViewModel.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

import Observation
import Foundation
@Observable
@MainActor

final class WarmingViewModel {
    
    // États de l'écran : rien / chargement / données + tendance (°C/décennie) / erreur.
    enum State {
        case rien
        case chargement
        case chargementDeja([YearTemperature],Double)
        case erreur(String)
    }
    
    /// Mode d'affichage choisi par l'utilisateur (bouton segmenté)
    enum DisplayMode: String, CaseIterable, Identifiable {
        case grap = "Graphique"
        case cards = "Cartes"
        var id: String { rawValue }
    }
    
    var state: State = .rien
    var displayMode: DisplayMode = .grap
    var showCacheBanner = false
    
    @ObservationIgnored private let service: CapableService
    
    // Le service par défaut est créé DANS l'init → pas d'avertissement MainActor.
    // Utilisé par : WarmingView (@State private var vm = WarmingViewModel()) ; tests (service injecté).
    init(service: CapableService? = nil) {
        self.service = service ?? CapableService()
    }
    
    // Charge les températures annuelles du lieu, de 1981 à la dernière année complète
    func load(place: Place) async {
        state = .chargement
        do {
            let lastYear = Calendar.current.component(.year, from: .now) - 1
            let fetched = try await service.yearlyTemperatures(lat: place.latitude, lon: place.longitude, endYear: lastYear)
            state = .chargementDeja(fetched.value, Warming.trendPerDecade(fetched.value))
            if fetched.fromCache { await flashCacheBanner() }
        } catch is CancellationError {
            // l'utilisateur a changé de lieu pendant le chargement : rien à afficher
        } catch {
            state = .erreur(AppError.userMessage(for: error))
        }
    }

    // Données chargées (vide sinon).
    var data: [YearTemperature] {
        if case .chargementDeja(let data, _) = state { return data }
        return []
    }

    // Droite de tendance pour le graphique.
    var trendLine: LinearFit? {
        Warming.linearFit(data)
    }

    // Moyenne de toutes les années (référence pour colorer les cartes).
    var meanTemperature: Double {
        data.isEmpty ? 0 : data.map(\.celsius).reduce(0, +) / Double(data.count)
    }

    // Écart d'une année à la moyenne : < 0 bleu, > 0 rouge.
    // Utilisé par : WarmingView (couleur des cartes).
    func anomaly(of item: YearTemperature) -> Double {
        item.celsius - meanTemperature
    }

    // Phrase de réponse à « de combien ? ».
    // Utilisé par : WarmingView (titre au-dessus du graphique).
    func answer(for placeName: String) -> String {
        guard let first = data.first?.year, let last = data.last?.year else { return "" }
        let trend = Warming.trendPerDecade(data)
        let total = Warming.totalWarming(data)
        let verb = total >= 0 ? "s'est réchauffé" : "s'est refroidi"
        return String(format: "%@ %@ d'environ %.1f °C entre %d et %d (tendance %+.2f °C par décennie).",
                      placeName, verb, abs(total), first, last, trend)
    }

    // Mesure complémentaire : moyenne des 10 dernières années − 10 premières.
    // Utilisé par : WarmingView (ligne sous la phrase principale).
    var decadeComparison: String? {
        guard let diff = Warming.decadeDifference(data),
              let first = data.first?.year, let last = data.last?.year else { return nil }
        return String(format: "Écart entre les moyennes %d–%d et %d–%d : %+.2f °C.",
                      first, first + 9, last - 9, last, diff)
    }

    // Affiche le bandeau « Données en cache » pendant 2 secondes.
    private func flashCacheBanner() async {
        showCacheBanner = true
        try? await Task.sleep(for: .seconds(2))
        showCacheBanner = false
    }

}
