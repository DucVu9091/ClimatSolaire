//
//  GeoModels.swift
//  ClimatSolaire
//
//  Created by tplocal on 09/12/2026.
//

//  Modèles du géocodage Nominatim (choix du lieu) et des feux FIRMS (Fonctionnalité 4).
//

import Foundation

/// Un résultat de recherche Nominatim (/search ou /reverse, format jsonv2).
/// Nominatim renvoie lat/lon sous forme de TEXTE ("47.9027"), d'où la conversion dans `place`.
/// Utilisé par : NominatimService, PlaceSearchViewModel, PlacePickerView (liste des résultats).
struct NominatimPlace: Decodable, Hashable, Identifiable {
    let place_id: Int
    let lat: String
    let lon: String
    let display_name: String
    let name: String?

    var id: Int { place_id }

    /// Convertit le résultat en Place utilisable par toute l'application (nil si coordonnées illisibles).
    var place: Place? {
        guard let latitude = Double(lat), let longitude = Double(lon) else { return nil }
        var shortName = display_name.components(separatedBy: ",").first ?? display_name
        if let name, !name.isEmpty {
            shortName = name
        }
        return Place(name: shortName, latitude: latitude, longitude: longitude)
    }
}

/// Rectangle géographique (ouest, sud, est, nord) attendu par l'API FIRMS « area ».
/// Utilisé par : GeoCalc.boundingBox, FirmsService.
struct BoundingBox: Hashable {
    let west: Double
    let south: Double
    let east: Double
    let north: Double

    /// Texte « ouest,sud,est,nord » inséré dans l'URL FIRMS.
    var firmsText: String {
        String(format: "%.4f,%.4f,%.4f,%.4f", west, south, east, north)
    }
}

/// Un intervalle de dates [start, end] (inclus), découpé pour respecter DAY_RANGE ≤ 5.
/// Utilisé par : GeoCalc.dateChunks, FirmsService.fetchDetections.
struct DateChunk: Hashable {
    let start: Date
    let days: Int   // 1…5
}

/// Une détection FIRMS = un pixel « chaud » vu par le satellite (PAS un incendie entier).
/// Utilisé par : FirmsService.parseCSV, FireStats, FiresViewModel, FiresView (carte).
struct FireDetection: Hashable, Identifiable {
    let id = UUID()
    let latitude: Double
    let longitude: Double
    let date: String        // acq_date "AAAA-MM-JJ"
    let time: String        // acq_time "HHMM" (UTC)
    let frp: Double         // Fire Radiative Power (MW) : intensité du feu
    let confidence: String  // VIIRS : "l" (faible), "n" (nominale), "h" (haute)
}

/// Période couverte par une source FIRMS (réponse de data_availability).
/// Utilisé par : FirmsService.availability, FireSourcePlanner.
struct SourceAvailability: Hashable {
    let source: String
    let minDate: Date
    let maxDate: Date
}

/// Statistiques affichées sous la carte des feux.
/// Utilisé par : FireStats.summarize, FiresViewModel, FiresView.
struct FireSummary: Hashable {
    let count: Int                  // nombre de détections sur la période
    let busiestDay: DayCount?       // jour le plus actif
    let strongest: FireDetection?   // détection à la plus forte puissance radiative (FRP)
    let perDay: [DayCount]          // histogramme jour par jour (bonus)

    struct DayCount: Hashable, Identifiable {
        let date: Date
        let count: Int
        var id: Date { date }
    }
}
