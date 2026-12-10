//
//  SolarViewModel.swift
//  ClimatSolaire
//
//  ViewModel de la Fonctionnalité 2 (production d'un toit solaire).
//  L'ensoleillement est téléchargé UNE fois par lieu ; ensuite, chaque modification du formulaire
//  recalcule instantanément la production (propriété calculée `estimate`, sans réseau).
//

import Foundation
import Observation

@Observable
@MainActor
final class SolarViewModel {

    enum State {
        case idle
        case loading
        case loaded([MonthlyIrradiance])
        case failed(String)
    }

    /// L'utilisateur décrit son installation par sa puissance OU par sa surface.
    enum InputMode: String, CaseIterable, Identifiable {
        case power = "Puissance (kWc)"
        case area = "Surface (m²)"
        var id: String { rawValue }
    }

    var state: State = .idle
    var showCacheBanner = false

    // Formulaire
    var inputMode: InputMode = .power
    var peakPowerInput: Double = SolarDefaults.peakPowerKWc
    var areaInput: Double = SolarCalc.area(peakPowerKWc: SolarDefaults.peakPowerKWc)
    var performanceRatio: Double = SolarDefaults.performanceRatio
    var tiltFactor: Double = SolarDefaults.tiltFactor

    @ObservationIgnored private let service: CapableService

    /// Utilisé par : SolarView ; tests (service injecté).
    init(service: CapableService? = nil) {
        self.service = service ?? CapableService()
    }

    /// Télécharge (ou lit en cache) l'ensoleillement mensuel du lieu.
    /// Utilisé par : SolarView (.task(id:) et bouton « Réessayer »).
    func load(place: Place) async {
        state = .loading
        do {
            let fetched = try await service.monthlyIrradiance(lat: place.latitude, lon: place.longitude)
            state = .loaded(fetched.value)
            if fetched.fromCache { await flashCacheBanner() }
        } catch is CancellationError {
        } catch {
            state = .failed(AppError.userMessage(for: error))
        }
    }

    /// Puissance crête réellement utilisée (saisie directe, ou surface × rendement).
    /// Utilisé par : estimate, SolarView (synchronisation avec AppState pour l'onglet Rentabilité).
    var effectivePeakPower: Double {
        switch inputMode {
        case .power: return max(0, peakPowerInput)
        case .area: return SolarCalc.peakPower(areaM2: areaInput)
        }
    }

    /// Surface de panneaux équivalente (affichage informatif).
    var equivalentArea: Double {
        SolarCalc.area(peakPowerKWc: effectivePeakPower)
    }

    /// Résultat du calcul (nil tant que l'ensoleillement n'est pas chargé).
    /// Utilisé par : SolarView (chiffres clés + graphique mensuel).
    var estimate: SolarEstimate? {
        guard case .loaded(let irradiance) = state else { return nil }
        return SolarCalc.estimate(irradiance: irradiance,
                                  peakPowerKWc: effectivePeakPower,
                                  performanceRatio: performanceRatio,
                                  tiltFactor: tiltFactor)
    }

    /// Remet les hypothèses avancées à leurs valeurs par défaut.
    /// Utilisé par : SolarView (bouton « Valeurs par défaut »).
    func resetAssumptions() {
        performanceRatio = SolarDefaults.performanceRatio
        tiltFactor = SolarDefaults.tiltFactor
    }

    private func flashCacheBanner() async {
        showCacheBanner = true
        try? await Task.sleep(for: .seconds(2))
        showCacheBanner = false
    }
}
