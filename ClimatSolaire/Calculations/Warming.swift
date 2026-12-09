//
//  Warming.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

import Foundation

/// Droite de tendance y = slope × année + intercept.
/// Utilisé par : Warming.linearFit, WarmingView (tracé de la droite sur le graphique).
struct LinearFit: Hashable {
    let slope: Double      // °C par an
    let intercept: Double

    /// Valeur de la droite pour une année donnée.
    func value(at year: Int) -> Double {
        slope * Double(year) + intercept
    }
}

enum Warming {

    /// Valeur utilisée par NASA POWER pour « donnée manquante ».
    static let fillValue = -999.0

    /// Construit la température moyenne de chaque année à partir de la réponse MENSUELLE de NASA POWER.
    /// - Les clés sont "AAAAMM" ; le mois "13" est la moyenne annuelle déjà calculée par la NASA.
    /// - Si "AAAA13" manque, on fait la moyenne des 12 mois (année ignorée s'il manque un mois).
    /// - Les valeurs -999 (manquantes) sont ignorées.
    /// Utilisé par : CapableService.yearlyTemperatures.
    static func annualMeans(fromMonthly values: [String: Double]) -> [YearTemperature] {
        var monthsByYear: [Int: [Int: Double]] = [:]
        for (key, value) in values {
            guard key.count == 6,
                  let year = Int(key.prefix(4)),
                  let month = Int(key.suffix(2)),
                  value > fillValue + 1 else { continue }
            monthsByYear[year, default: [:]][month] = value
        }

        var result: [YearTemperature] = []
        for (year, months) in monthsByYear {
            if let annual = months[13] {
                result.append(YearTemperature(year: year, celsius: annual))
            } else {
                let twelve = (1...12).compactMap { months[$0] }
                if twelve.count == 12 {
                    result.append(YearTemperature(year: year, celsius: twelve.reduce(0, +) / 12))
                }
            }
        }
        return result.sorted { $0.year < $1.year }
    }

    /// Régression linéaire (moindres carrés) de la température en fonction de l'année.
    /// Renvoie nil s'il y a moins de 2 années.
    /// Utilisé par : trendPerDecade, WarmingView (droite de tendance).
    static func linearFit(_ data: [YearTemperature]) -> LinearFit? {
        guard data.count >= 2 else { return nil }
        let n = Double(data.count)
        let xs = data.map { Double($0.year) }
        let ys = data.map(\.celsius)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n
        var numerator = 0.0
        var denominator = 0.0
        for (x, y) in zip(xs, ys) {
            numerator += (x - meanX) * (y - meanY)
            denominator += (x - meanX) * (x - meanX)
        }
        guard denominator > 0 else { return nil }
        let slope = numerator / denominator
        return LinearFit(slope: slope, intercept: meanY - slope * meanX)
    }

    /// Pente de la droite de tendance, en °C par DÉCENNIE (mesure principale retenue).
    /// Pourquoi : elle utilise toutes les années (moins sensible à une année exceptionnelle)
    /// et c'est l'unité utilisée par le GIEC.
    /// Utilisé par : WarmingViewModel, phrase de réponse de WarmingView.
    static func trendPerDecade(_ data: [YearTemperature]) -> Double {
        (linearFit(data)?.slope ?? 0) * 10
    }

    /// Réchauffement total estimé sur la période = pente × nombre d'années écoulées.
    /// Ex. : +0,45 °C/décennie entre 1981 et 2025 → +1,98 °C.
    /// Utilisé par : WarmingViewModel (phrase « … s'est réchauffé de X °C depuis 1981 »).
    static func totalWarming(_ data: [YearTemperature]) -> Double {
        guard let first = data.first?.year, let last = data.last?.year else { return 0 }
        return trendPerDecade(data) / 10 * Double(last - first)
    }

    /// Deuxième mesure : moyenne des `count` dernières années − moyenne des `count` premières.
    /// Renvoie nil s'il n'y a pas assez d'années (il en faut 2 × count).
    /// Utilisé par : WarmingViewModel (mesure complémentaire affichée sous la phrase principale).
    static func decadeDifference(_ data: [YearTemperature], count: Int = 10) -> Double? {
        guard count > 0, data.count >= 2 * count else { return nil }
        let sorted = data.sorted { $0.year < $1.year }
        let firstMean = sorted.prefix(count).map(\.celsius).reduce(0, +) / Double(count)
        let lastMean = sorted.suffix(count).map(\.celsius).reduce(0, +) / Double(count)
        return lastMean - firstMean
    }
}
