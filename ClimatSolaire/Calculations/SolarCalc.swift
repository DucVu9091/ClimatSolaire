//
//  SolarCalc.swift
//  ClimatSolaire
//
//  Calculs PURS de la Fonctionnalité 2 (« combien un toit produirait-il ? »).
//
//  Modèle (expliqué aussi dans le README et dans l'écran « Comment est-ce calculé ? ») :
//    E_mois (kWh) = H_mois × jours × F_inclinaison × P_c × PR
//  avec
//    H_mois        : ensoleillement moyen journalier du mois, plan horizontal, ciel réel
//                    (NASA POWER ALLSKY_SFC_SW_DWN, kWh/m²/jour)
//    F_inclinaison : gain d'un toit incliné orienté sud par rapport à l'horizontale (≈ 1,10)
//    P_c           : puissance crête (kWc). Par définition, 1 kWc produit 1 kW sous 1 000 W/m²,
//                    donc 1 kWh/m² reçu → 1 kWh produit par kWc, avant pertes.
//    PR            : ratio de performance (≈ 0,80) qui regroupe toutes les pertes.
//
import Foundation

enum SolarCalc {

    /// Nombre de jours de chaque mois (année non bissextile ; l'écart est négligeable).
    static let daysInMonth = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    /// Puissance crête (kWc) d'une surface de panneaux : surface × rendement du module.
    /// Ex. : 15 m² × 0,21 = 3,15 kWc.
    /// Utilisé par : SolarViewModel (quand l'utilisateur saisit une surface).
    static func peakPower(areaM2: Double, efficiency: Double = SolarDefaults.moduleEfficiency) -> Double {
        max(0, areaM2) * efficiency
    }

    /// Surface (m²) nécessaire pour une puissance crête donnée : kWc ÷ rendement.
    /// Utilisé par : SolarViewModel (affichage de la surface équivalente).
    static func area(peakPowerKWc: Double, efficiency: Double = SolarDefaults.moduleEfficiency) -> Double {
        efficiency > 0 ? max(0, peakPowerKWc) / efficiency : 0
    }

    /// Ensoleillement horizontal annuel (kWh/m²/an) = Σ H_mois × jours.
    /// Utilisé par : estimate (pour l'affichage et la comparaison PVGIS).
    static func annualIrradiation(_ irradiance: [MonthlyIrradiance]) -> Double {
        irradiance.reduce(0) { total, item in
            guard (1...12).contains(item.month) else { return total }
            return total + item.kWhPerM2PerDay * Double(daysInMonth[item.month - 1])
        }
    }

    /// Production espérée mois par mois et sur l'année.
    /// Utilisé par : SolarViewModel.recompute et PaybackViewModel.load.
    static func estimate(irradiance: [MonthlyIrradiance],
                         peakPowerKWc: Double,
                         performanceRatio: Double = SolarDefaults.performanceRatio,
                         tiltFactor: Double = SolarDefaults.tiltFactor) -> SolarEstimate {
        let power = max(0, peakPowerKWc)
        let monthly = irradiance
            .filter { (1...12).contains($0.month) }
            .sorted { $0.month < $1.month }
            .map { item -> MonthlyProduction in
                let days = Double(daysInMonth[item.month - 1])
                let kWh = item.kWhPerM2PerDay * days * tiltFactor * power * performanceRatio
                return MonthlyProduction(month: item.month, kWh: kWh)
            }
        return SolarEstimate(peakPowerKWc: power,
                             annualKWh: monthly.map(\.kWh).reduce(0, +),
                             monthly: monthly,
                             annualIrradiationKWhPerM2: annualIrradiation(irradiance))
    }
}
