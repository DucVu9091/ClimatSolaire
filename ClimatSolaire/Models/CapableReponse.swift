//
//  CapableReponse.swift
//  ClimatSolaire
//
//  Created by tplocal on 07/12/2026.
//

import Foundation

/// Racine de la réponse NASA POWER (temporalités monthly et climatology).
/// Utilisé par : CapableService.decodeParameter(_:from:).
struct CapableReponse: Decodable {
    let properties: Properties

    struct Properties: Decodable {
        /// Nom du paramètre (ex. "T2M", "ALLSKY_SFC_SW_DWN") → (clé de période → valeur).
        let parameter: [String: [String: Double]]
    }
}

/// Température moyenne d'une année (un point du graphique / une carte de la Fonctionnalité 1).
/// Utilisé par : CapableService.yearlyTemperatures, Warming, WarmingViewModel, WarmingView.
struct YearTemperature: Codable, Hashable, Identifiable {
    let year: Int
    let celsius: Double
    var id: Int { year }
}

/// Ensoleillement moyen d'un mois (Fonctionnalité 2).
/// `kWhPerM2PerDay` : rayonnement solaire global reçu au sol, ciel réel, plan horizontal
/// (paramètre ALLSKY_SFC_SW_DWN), en moyenne journalière sur la période de climatologie.
/// Utilisé par : CapableService.monthlyIrradiance, SolarCalc, SolarViewModel.
struct MonthlyIrradiance: Codable, Hashable, Identifiable {
    let month: Int              // 1 = janvier … 12 = décembre
    let kWhPerM2PerDay: Double
    var id: Int { month }
}

/// Résultat d'un service + indicateur « vient du cache ».
/// Utilisé par : CapableService (cache NASA POWER) et les ViewModels qui affichent le bandeau « Données en cache ».
struct Fetched<Value> {
    let value: Value
    let fromCache: Bool
}
