//
//  PaybackViewModel.swift
//  ClimatSolaire
//
//  ViewModel de la Fonctionnalité 3 (temps de retour sur investissement).
//  Croise : production (F2, NASA POWER) + prix du kWh (CRE) + coût de l'installation + tarif de rachat.
//  Toutes les hypothèses sont modifiables ; le résultat est recalculé instantanément.
//

import Foundation
import Observation

@Observable
@MainActor
final class PaybackViewModel {

    enum State {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    var state: State = .idle
    var showCacheBanner = false

    // Données chargées
    private(set) var irradiance: [MonthlyIrradiance] = []
    private(set) var tariff: ElectricityTariff?

    // Hypothèses modifiables
    var peakPowerKWc: Double = SolarDefaults.peakPowerKWc
    var useCustomCost = false
    var customCost: Double = 7_500
    var electricityPrice: Double = EconomyDefaults.fallbackElectricityPrice
    var feedInTariff: Double = EconomyDefaults.feedInTariff
    var selfConsumptionRate: Double = EconomyDefaults.selfConsumptionRate
    var annualPriceIncrease: Double = EconomyDefaults.annualPriceIncrease

    @ObservationIgnored private var lastLoadedPlaceID: String?
    @ObservationIgnored private let powerService: CapableService
    @ObservationIgnored private let creService: CREService

    /// Utilisé par : PaybackView ; tests (services injectés).
    init(powerService: CapableService? = nil, creService: CREService? = nil) {
        self.powerService = powerService ?? CapableService()
        self.creService = creService ?? CREService()
    }

    /// Charge seulement si le lieu a changé depuis le dernier chargement réussi
    /// (en revenant sur l'onglet, on garde les hypothèses modifiées par l'utilisateur).
    /// Utilisé par : PaybackView (.task(id:)).
    func loadIfNeeded(place: Place) async {
        if case .loaded = state, lastLoadedPlaceID == place.id { return }
        await load(place: place)
    }

    /// Charge EN PARALLÈLE l'ensoleillement (NASA POWER) et le tarif CRE (async let).
    /// Utilisé par : PaybackView (.task(id:) et bouton « Réessayer »).
    func load(place: Place) async {
        state = .loading
        do {
            async let irradianceTask = powerService.monthlyIrradiance(lat: place.latitude, lon: place.longitude)
            async let tariffTask = creService.currentBasePrice()
            let fetched = try await irradianceTask
            let currentTariff = await tariffTask
            irradiance = fetched.value
            tariff = currentTariff
            electricityPrice = currentTariff.pricePerKWh
            state = .loaded
            lastLoadedPlaceID = place.id
            if fetched.fromCache { await flashCacheBanner() }
        } catch is CancellationError {
        } catch {
            state = .failed(AppError.userMessage(for: error))
        }
    }

    /// Production annuelle de la 1re année, avec les hypothèses par défaut de la Fonctionnalité 2.
    var annualProduction: Double {
        SolarCalc.estimate(irradiance: irradiance, peakPowerKWc: peakPowerKWc).annualKWh
    }

    /// Prix de référence interpolé pour la puissance choisie.
    /// Utilisé par : PaybackView (affiché comme proposition), installationCost.
    var referenceCost: Double {
        PaybackCalc.referenceCost(peakPowerKWc: peakPowerKWc)
    }

    /// Coût retenu : devis de l'utilisateur s'il en a saisi un, sinon le prix de référence.
    var installationCost: Double {
        useCustomCost ? max(0, customCost) : referenceCost
    }

    /// Simulation complète (nil tant que rien n'est chargé).
    /// Utilisé par : PaybackView (temps de retour, gain annuel, graphique des gains cumulés).
    var result: PaybackResult? {
        guard case .loaded = state, !irradiance.isEmpty else { return nil }
        let inputs = PaybackInputs(annualProductionKWh: annualProduction,
                                   installationCost: installationCost,
                                   electricityPrice: electricityPrice,
                                   feedInTariff: feedInTariff,
                                   selfConsumptionRate: selfConsumptionRate,
                                   annualPriceIncrease: annualPriceIncrease,
                                   annualDegradation: SolarDefaults.annualDegradation,
                                   horizonYears: EconomyDefaults.horizonYears)
        return PaybackCalc.simulate(inputs)
    }

    /// Remet les hypothèses économiques par défaut (le prix CRE téléchargé est conservé).
    /// Utilisé par : PaybackView (bouton « Valeurs par défaut »).
    func resetAssumptions() {
        useCustomCost = false
        feedInTariff = EconomyDefaults.feedInTariff
        selfConsumptionRate = EconomyDefaults.selfConsumptionRate
        annualPriceIncrease = EconomyDefaults.annualPriceIncrease
        electricityPrice = tariff?.pricePerKWh ?? EconomyDefaults.fallbackElectricityPrice
    }

    private func flashCacheBanner() async {
        showCacheBanner = true
        try? await Task.sleep(for: .seconds(2))
        showCacheBanner = false
    }
}
