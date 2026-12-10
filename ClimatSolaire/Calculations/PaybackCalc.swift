//
//  PaybackCalc.swift
//  ClimatSolaire
//
//  Calculs PURS de la Fonctionnalité 3 (temps de retour sur investissement).
//
//  Pour chaque année n (1, 2, 3…) :
//    production_n = production_1 × (1 − dégradation)^(n−1)
//    prix_n       = prix_1 × (1 + hausse)^(n−1)
//    gain_n       = production_n × [ τ × prix_n + (1 − τ) × tarif_rachat ]
//  où τ est le taux d'autoconsommation (kWh consommés sur place = kWh non achetés au réseau ;
//  kWh injectés = vendus au tarif de rachat, fixe pendant 20 ans).
//  Le temps de retour est le moment où la somme des gains dépasse le coût de l'installation.
//

import Foundation

enum PaybackCalc {

    /// Prix de référence (€) d'une installation de `peakPowerKWc` kWc, par interpolation linéaire
    /// entre les points de `table` (triés par puissance croissante).
    /// En dessous du premier point : même prix par kWc que le premier point.
    /// Au-delà du dernier : on prolonge la pente du dernier segment.
    /// Utilisé par : PaybackViewModel (coût proposé tant que l'utilisateur n'a pas saisi son devis).
    static func referenceCost(peakPowerKWc: Double,
                              table: [(kWc: Double, euros: Double)] = EconomyDefaults.referencePrices) -> Double {
        let points = table.sorted { $0.kWc < $1.kWc }
        guard let first = points.first, let last = points.last, peakPowerKWc > 0 else { return 0 }

        if peakPowerKWc <= first.kWc {
            return first.euros / first.kWc * peakPowerKWc
        }
        if peakPowerKWc >= last.kWc {
            guard points.count >= 2 else { return last.euros / last.kWc * peakPowerKWc }
            let previous = points[points.count - 2]
            let slope = (last.euros - previous.euros) / (last.kWc - previous.kWc)
            return last.euros + slope * (peakPowerKWc - last.kWc)
        }
        for index in 1..<points.count {
            let a = points[index - 1]
            let b = points[index]
            if peakPowerKWc <= b.kWc {
                let t = (peakPowerKWc - a.kWc) / (b.kWc - a.kWc)
                return a.euros + t * (b.euros - a.euros)
            }
        }
        return last.euros
    }

    /// Gain d'une année : part autoconsommée valorisée au prix du kWh, surplus au tarif de rachat.
    /// Utilisé par : simulate.
    static func yearlyGain(productionKWh: Double,
                           selfConsumptionRate: Double,
                           electricityPrice: Double,
                           feedInTariff: Double) -> Double {
        let rate = min(max(selfConsumptionRate, 0), 1)
        let selfConsumed = productionKWh * rate
        let injected = productionKWh * (1 - rate)
        return selfConsumed * electricityPrice + injected * feedInTariff
    }

    /// Simulation année par année et calcul du temps de retour (avec interpolation dans l'année).
    /// Ex. : cumul 7 000 € fin d'année 8, gain 900 € en année 9, coût 7 500 € → 8 + 500/900 ≈ 8,6 ans.
    /// Utilisé par : PaybackViewModel.recompute.
    static func simulate(_ inputs: PaybackInputs) -> PaybackResult {
        var years: [PaybackYear] = []
        var cumulative = 0.0
        var payback: Double?

        for n in 1...max(1, inputs.horizonYears) {
            let exponent = Double(n - 1)
            let production = inputs.annualProductionKWh * pow(1 - inputs.annualDegradation, exponent)
            let price = inputs.electricityPrice * pow(1 + inputs.annualPriceIncrease, exponent)
            let gain = yearlyGain(productionKWh: production,
                                  selfConsumptionRate: inputs.selfConsumptionRate,
                                  electricityPrice: price,
                                  feedInTariff: inputs.feedInTariff)
            let previous = cumulative
            cumulative += gain
            if payback == nil, cumulative >= inputs.installationCost, gain > 0 {
                payback = Double(n - 1) + (inputs.installationCost - previous) / gain
            }
            years.append(PaybackYear(year: n, production: production, gain: gain, cumulativeGain: cumulative))
        }

        return PaybackResult(cost: inputs.installationCost,
                             firstYearGain: years.first?.gain ?? 0,
                             paybackYears: payback,
                             years: years)
    }
}
