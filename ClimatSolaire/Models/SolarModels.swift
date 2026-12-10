//
//  SolarModels.swift
//  ClimatSolaire
//
//  Created by tplocal on 09/12/2026.
//  Modèles des résultats de calcul solaire et de rentabilité (Fonctionnalités 2 et 3).
//

import Foundation

/// Production estimée d'un mois.
/// Utilisé par : SolarCalc.estimate (création), SolarView (graphique mois par mois).
struct MonthlyProduction: Hashable, Identifiable {
    let month: Int
    let kWh: Double
    var id: Int { month }

    /// Nom court du mois en français (« janv. »), pour l'axe du graphique.
    var monthName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        return formatter.shortMonthSymbols[month - 1]
    }
}

/// Résultat complet de la Fonctionnalité 2.
/// Utilisé par : SolarCalc.estimate, SolarViewModel, SolarView, PaybackViewModel.
struct SolarEstimate: Hashable {
    let peakPowerKWc: Double            // puissance crête utilisée
    let annualKWh: Double               // production espérée par an
    let monthly: [MonthlyProduction]    // détail mois par mois
    let annualIrradiationKWhPerM2: Double // ensoleillement horizontal annuel (kWh/m²/an)

    /// Productible spécifique (kWh produits par kWc installé et par an) : sert à comparer avec PVGIS.
    var specificYield: Double {
        peakPowerKWc > 0 ? annualKWh / peakPowerKWc : 0
    }
}

/// Une ligne du tableau des gains année par année (Fonctionnalité 3).
/// Utilisé par : PaybackCalc.simulate, PaybackView (graphique des gains cumulés).
struct PaybackYear: Hashable, Identifiable {
    let year: Int               // 1 = première année après l'installation
    let production: Double      // kWh produits cette année (dégradation incluse)
    let gain: Double            // € gagnés cette année (économies + revente)
    let cumulativeGain: Double  // € cumulés depuis l'année 1
    var id: Int { year }
}

/// Résultat complet de la Fonctionnalité 3.
/// Utilisé par : PaybackCalc.simulate, PaybackViewModel, PaybackView.
struct PaybackResult: Hashable {
    let cost: Double                // coût de l'installation (€)
    let firstYearGain: Double       // gain de la première année (€)
    let paybackYears: Double?       // temps de retour (nil si non amorti sur l'horizon)
    let years: [PaybackYear]        // détail année par année
}

/// Hypothèses de rentabilité modifiables par l'utilisateur.
/// Utilisé par : PaybackViewModel (formulaire), PaybackCalc.simulate.
struct PaybackInputs: Hashable {
    var annualProductionKWh: Double
    var installationCost: Double
    var electricityPrice: Double        // €/kWh TTC (CRE, option Base)
    var feedInTariff: Double            // €/kWh (rachat du surplus)
    var selfConsumptionRate: Double     // 0…1
    var annualPriceIncrease: Double     // ex. 0,02 = +2 %/an
    var annualDegradation: Double       // ex. 0,005 = −0,5 %/an
    var horizonYears: Int
}
