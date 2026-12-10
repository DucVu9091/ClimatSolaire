//
//  GeoCalc.swift
//  ClimatSolaire
//
//  Calculs PURS géographiques et de découpage de dates (Fonctionnalité 4, NASA FIRMS).
//

import Foundation

/// Une requête FIRMS planifiée : quelle source, quels jours.
/// Utilisé par : GeoCalc.plannedRequests, FirmsService.fetchDetections.
struct FireRequest: Hashable {
    let source: String
    let chunk: DateChunk
}

enum GeoCalc {

    /// Longueur d'un degré de latitude (km), quasi constante sur Terre.
    static let kmPerDegreeLatitude = 111.32

    /// Calendrier UTC : FIRMS travaille en dates UTC.
    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// Carré de ± `radiusKm` autour d'un point.
    /// En latitude : 1° ≈ 111,32 km partout.
    /// En longitude : 1° ≈ 111,32 × cos(latitude) km → plus petit vers les pôles
    /// (≈ 74 km à Lille, 111 km à l'équateur), donc l'écart en degrés est plus GRAND au nord.
    /// Utilisé par : FiresViewModel.load (zone envoyée à FirmsService), FiresView (cadre sur la carte).
    static func boundingBox(latitude: Double, longitude: Double, radiusKm: Double) -> BoundingBox {
        let deltaLat = radiusKm / kmPerDegreeLatitude
        let cosLat = max(cos(latitude * .pi / 180), 0.01)   // évite la division par 0 aux pôles
        let deltaLon = radiusKm / (kmPerDegreeLatitude * cosLat)
        return BoundingBox(west: max(-180, longitude - deltaLon),
                           south: max(-90, latitude - deltaLat),
                           east: min(180, longitude + deltaLon),
                           north: min(90, latitude + deltaLat))
    }

    /// Nombre de jours de `start` à `end` INCLUS (même jour → 1).
    /// Utilisé par : dateChunks, FiresViewModel (contrôle de la durée maximale).
    static func dayCount(from start: Date, to end: Date) -> Int {
        let calendar = utcCalendar
        let a = calendar.startOfDay(for: start)
        let b = calendar.startOfDay(for: end)
        return (calendar.dateComponents([.day], from: a, to: b).day ?? 0) + 1
    }

    /// Découpe [start, end] en tranches de `maxDays` jours au plus (FIRMS : DAY_RANGE ≤ 5).
    /// Ex. : 1er juin → 12 juin, maxDays 5 → [1–5], [6–10], [11–12].
    /// Utilisé par : plannedRequests.
    static func dateChunks(from start: Date, to end: Date, maxDays: Int = FireDefaults.maxDaysPerRequest) -> [DateChunk] {
        let calendar = utcCalendar
        var cursor = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        guard cursor <= last, maxDays > 0 else { return [] }

        var chunks: [DateChunk] = []
        while cursor <= last {
            let remaining = dayCount(from: cursor, to: last)
            let days = min(maxDays, remaining)
            chunks.append(DateChunk(start: cursor, days: days))
            guard let next = calendar.date(byAdding: .day, value: days, to: cursor) else { break }
            cursor = next
        }
        return chunks
    }

    /// Planifie les requêtes : l'archive (SP) pour les jours qu'elle couvre, le quasi temps réel (NRT) après.
    /// `archiveEnd` = dernier jour couvert par l'archive (data_availability), nil si inconnu → tout en NRT.
    /// Utilisé par : FirmsService.fetchDetections.
    static func plannedRequests(from start: Date, to end: Date,
                                archiveEnd: Date?,
                                archiveSource: String = FireDefaults.archiveSource,
                                nrtSource: String = FireDefaults.nearRealTimeSource,
                                maxDays: Int = FireDefaults.maxDaysPerRequest) -> [FireRequest] {
        let calendar = utcCalendar
        guard let archiveEnd else {
            return dateChunks(from: start, to: end, maxDays: maxDays).map { FireRequest(source: nrtSource, chunk: $0) }
        }
        let archiveLastDay = calendar.startOfDay(for: archiveEnd)
        var requests: [FireRequest] = []

        // Partie couverte par l'archive SP
        let spEnd = min(calendar.startOfDay(for: end), archiveLastDay)
        if calendar.startOfDay(for: start) <= spEnd {
            requests += dateChunks(from: start, to: spEnd, maxDays: maxDays).map { FireRequest(source: archiveSource, chunk: $0) }
        }
        // Partie plus récente → NRT
        if let nrtStartCandidate = calendar.date(byAdding: .day, value: 1, to: archiveLastDay) {
            let nrtStart = max(calendar.startOfDay(for: start), nrtStartCandidate)
            if nrtStart <= calendar.startOfDay(for: end) {
                requests += dateChunks(from: nrtStart, to: end, maxDays: maxDays).map { FireRequest(source: nrtSource, chunk: $0) }
            }
        }
        return requests
    }

    /// Date au format "AAAA-MM-JJ" (UTC), attendu dans l'URL FIRMS.
    /// Utilisé par : FirmsService, FireStats.
    static func firmsDateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// Lecture inverse de firmsDateString.
    /// Utilisé par : FireStats (histogramme), FirmsService.parseAvailability.
    static func parseFirmsDate(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: text.trimmingCharacters(in: .whitespaces))
    }
}
