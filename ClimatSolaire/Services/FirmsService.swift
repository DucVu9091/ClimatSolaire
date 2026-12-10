//
//  FirmsService.swift
//  ClimatSolaire
//
//  Détections de feux actifs NASA FIRMS, API « area » (CSV) — Fonctionnalité 4.
//  URL : /api/area/csv/[MAP_KEY]/[SOURCE]/[ouest,sud,est,nord]/[DAY_RANGE 1..5]/[DATE AAAA-MM-JJ]
//  - Une requête couvre 5 jours au maximum → une période est découpée (GeoCalc.dateChunks).
//  - Les requêtes sont lancées EN PARALLÈLE (TaskGroup), par paquets de 4 pour respecter le quota.
//  - Archive (SP) pour les dates anciennes, quasi temps réel (NRT) pour les récentes :
//    la limite est lue dans l'API data_availability.
//

import Foundation

struct FirmsService {

    private let client: any NetworkClient
    private let keyStore: FirmsKeyStore

    /// Utilisé par : FiresViewModel ; tests avec MockNetworkClient.
    init(client: (any NetworkClient)? = nil, keyStore: FirmsKeyStore? = nil) {
        self.client = client ?? URLSessionClient()
        self.keyStore = keyStore ?? FirmsKeyStore()
    }

    /// Toutes les détections dans `box` entre `start` et `end` (inclus).
    /// Utilisé par : FiresViewModel.load.
    func fetchDetections(in box: BoundingBox, from start: Date, to end: Date) async throws -> [FireDetection] {
        guard let key = keyStore.currentKey() else { throw AppError.missingFirmsKey }

        // 1) Jusqu'où va l'archive SP ? (si l'API échoue, on passe tout en NRT)
        let archiveEnd = (try? await availability(key: key))?
            .first { $0.source == FireDefaults.archiveSource }?.maxDate

        // 2) Plan des requêtes (source + tranche de ≤ 5 jours)
        let requests = GeoCalc.plannedRequests(from: start, to: end, archiveEnd: archiveEnd)

        // 3) Exécution par paquets parallèles
        var all: [FireDetection] = []
        let batchSize = FireDefaults.maxParallelRequests
        for batchStart in stride(from: 0, to: requests.count, by: batchSize) {
            let batch = Array(requests[batchStart..<min(batchStart + batchSize, requests.count)])
            let part = try await withThrowingTaskGroup(of: [FireDetection].self) { group in
                for request in batch {
                    group.addTask { try await fetchChunk(request, box: box, key: key) }
                }
                var collected: [FireDetection] = []
                for try await detections in group {
                    collected += detections
                }
                return collected
            }
            all += part
        }
        return all
    }

    /// Une requête « area » (une source, ≤ 5 jours).
    /// Utilisé par : fetchDetections.
    private func fetchChunk(_ request: FireRequest, box: BoundingBox, key: String) async throws -> [FireDetection] {
        let date = GeoCalc.firmsDateString(request.chunk.start)
        let path = "\(AppConfig.firmsBaseURL)/area/csv/\(key)/\(request.source)/\(box.firmsText)/\(request.chunk.days)/\(date)"
        guard let url = URL(string: path) else { throw URLError(.badURL) }
        let data = try await client.data(for: makeRequest(url, timeout: 60))
        return try Self.parseCSV(String(decoding: data, as: UTF8.self))
    }

    /// Périodes couvertes par chaque source (API data_availability).
    /// Utilisé par : fetchDetections.
    func availability(key: String) async throws -> [SourceAvailability] {
        guard let url = URL(string: "\(AppConfig.firmsBaseURL)/data_availability/csv/\(key)/ALL") else {
            throw URLError(.badURL)
        }
        let data = try await client.data(for: makeRequest(url))
        return Self.parseAvailability(String(decoding: data, as: UTF8.self))
    }

    /// Lit le CSV FIRMS (séparateur « , », point décimal, en-tête en 1re ligne).
    /// Colonnes utilisées (retrouvées par nom) : latitude, longitude, acq_date, acq_time, frp, confidence.
    /// Si la clé est refusée, FIRMS renvoie un texte « Invalid MAP_KEY » au lieu du CSV.
    /// Utilisé par : fetchChunk, tests.
    static func parseCSV(_ text: String) throws -> [FireDetection] {
        let lines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
        guard let headerLine = lines.first else { return [] }
        if headerLine.lowercased().contains("invalid") { throw AppError.invalidFirmsKey }

        let header = headerLine.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        func index(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let iLat = index("latitude"), let iLon = index("longitude"), let iDate = index("acq_date") else {
            throw AppError.decoding("CSV FIRMS sans en-tête attendu")
        }
        let iTime = index("acq_time")
        let iFrp = index("frp")
        let iConfidence = index("confidence")

        return lines.dropFirst().compactMap { line in
            let cells = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard cells.count > max(iLat, iLon, iDate),
                  let lat = NumberParsing.double(from: cells[iLat]),
                  let lon = NumberParsing.double(from: cells[iLon]) else { return nil }
            func cell(_ i: Int?) -> String { i.flatMap { $0 < cells.count ? cells[$0] : nil } ?? "" }
            return FireDetection(latitude: lat,
                                 longitude: lon,
                                 date: cells[iDate],
                                 time: cell(iTime),
                                 frp: NumberParsing.double(from: cell(iFrp)) ?? 0,
                                 confidence: cell(iConfidence))
        }
    }

    /// Lit le CSV de data_availability : « data_id,min_date,max_date ».
    /// Utilisé par : availability, tests.
    static func parseAvailability(_ text: String) -> [SourceAvailability] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n").map(String.init)
        return lines.dropFirst().compactMap { line in
            let cells = line.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard cells.count >= 3,
                  let minDate = GeoCalc.parseFirmsDate(cells[1]),
                  let maxDate = GeoCalc.parseFirmsDate(cells[2]) else { return nil }
            return SourceAvailability(source: cells[0], minDate: minDate, maxDate: maxDate)
        }
    }
}
