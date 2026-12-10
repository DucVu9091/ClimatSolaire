//
//  FireStats.swift
//  ClimatSolaire
//
//  Statistiques PURES sur les détections de feux (Fonctionnalité 4).
//

import Foundation

/// Niveau de confiance minimal choisi par l'utilisateur (filtre bonus).
/// Utilisé par : FiresViewModel (Picker), FireStats.filter.
enum ConfidenceFilter: String, CaseIterable, Identifiable {
    case all = "Toutes"
    case nominal = "Nominale +"
    case high = "Haute"
    var id: String { rawValue }
}

enum FireStats {

    /// Garde les détections dont la confiance VIIRS atteint le niveau demandé
    /// ("l" = low, "n" = nominal, "h" = high).
    /// Utilisé par : FiresViewModel.applyFilter.
    static func filter(_ detections: [FireDetection], minimum: ConfidenceFilter) -> [FireDetection] {
        switch minimum {
        case .all:
            return detections
        case .nominal:
            return detections.filter { ["n", "h", "nominal", "high"].contains($0.confidence.lowercased()) }
        case .high:
            return detections.filter { ["h", "high"].contains($0.confidence.lowercased()) }
        }
    }

    /// Calcule le nombre de détections, le jour le plus actif, la détection la plus intense (FRP max)
    /// et l'histogramme jour par jour.
    /// Utilisé par : FiresViewModel.applyFilter → FiresView (chiffres clés et histogramme).
    static func summarize(_ detections: [FireDetection]) -> FireSummary {
        var countsByDay: [String: Int] = [:]
        for detection in detections {
            countsByDay[detection.date, default: 0] += 1
        }
        let perDay = countsByDay
            .compactMap { key, value -> FireSummary.DayCount? in
                guard let date = GeoCalc.parseFirmsDate(key) else { return nil }
                return FireSummary.DayCount(date: date, count: value)
            }
            .sorted { $0.date < $1.date }

        let busiest = perDay.max { $0.count < $1.count }
        let strongest = detections.max { $0.frp < $1.frp }
        return FireSummary(count: detections.count, busiestDay: busiest, strongest: strongest, perDay: perDay)
    }
}
