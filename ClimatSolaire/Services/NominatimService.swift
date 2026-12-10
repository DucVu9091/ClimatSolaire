//
//  NominatimService.swift
//  ClimatSolaire
//
//  Created by tplocal on 09/12/2026.
//
//  Géocodage avec Nominatim (OpenStreetMap) pour le choix du lieu :
//   - recherche « texte → coordonnées » (/search) ;
//   - géocodage inverse « coordonnées → nom » après un appui long sur la carte ou le GPS (/reverse).
//  Politique d'usage respectée : User-Agent identifiant l'application, 1 requête/seconde au maximum
//  (RequestThrottle), et recherche seulement quand l'utilisateur valide (pas à chaque frappe).
//
import Foundation

/// Garantit un délai minimal entre deux requêtes, même si plusieurs écrans en lancent en même temps.
/// C'est un `actor` : ses variables ne sont jamais modifiées par deux tâches à la fois.
/// Utilisé par : NominatimService (instance partagée `throttle`).
actor RequestThrottle {
    private let minInterval: Duration
    private var lastRequest: ContinuousClock.Instant?

    init(minInterval: TimeInterval) {
        self.minInterval = .milliseconds(Int(minInterval * 1000))
    }

    /// Attend si la requête précédente date de moins de `minInterval`, puis note l'heure.
    func waitTurn() async {
        let clock = ContinuousClock()
        if let lastRequest {
            let next = lastRequest.advanced(by: minInterval)
            if next > clock.now {
                try? await Task.sleep(until: next, clock: clock)
            }
        }
        lastRequest = clock.now
    }
}

struct NominatimService {

    /// Un seul « portier » pour toute l'application → 1 requête/s au total.
    static let throttle = RequestThrottle(minInterval: AppConfig.nominatimMinInterval)

    private let client: any NetworkClient

    /// Utilisé par : PlaceSearchViewModel ; les tests injectent un MockNetworkClient.
    init(client: (any NetworkClient)? = nil) {
        self.client = client ?? URLSessionClient()
    }

    /// Recherche un texte (adresse, ville, pays) → liste de lieux possibles (10 au maximum).
    /// Utilisé par : PlaceSearchViewModel.search (bouton « Rechercher » / touche Entrée).
    func search(_ query: String) async throws -> [NominatimPlace] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var components = URLComponents(string: "\(AppConfig.nominatimBaseURL)/search")
        components?.queryItems = [
            URLQueryItem(name: "q", value: trimmed),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "limit", value: "10")
        ]
        guard let url = components?.url else { throw URLError(.badURL) }
        let data = try await throttledData(url)
        return try Self.parseSearch(data)
    }

    /// Coordonnées → nom du lieu (niveau ville). Renvoie nil si Nominatim ne trouve rien (en mer par ex.).
    /// Utilisé par : PlaceSearchViewModel.selectCoordinate (appui long) et useCurrentLocation (GPS).
    func reverse(lat: Double, lon: Double) async throws -> NominatimPlace? {
        var components = URLComponents(string: "\(AppConfig.nominatimBaseURL)/reverse")
        components?.queryItems = [
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lon", value: String(lon)),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "zoom", value: "10")
        ]
        guard let url = components?.url else { throw URLError(.badURL) }
        let data = try await throttledData(url)
        return try? JSONDecoder().decode(NominatimPlace.self, from: data)
    }

    /// Attend son tour (1 req/s) puis télécharge avec User-Agent et langue française.
    private func throttledData(_ url: URL) async throws -> Data {
        await Self.throttle.waitTurn()
        var request = makeRequest(url)
        request.setValue("fr", forHTTPHeaderField: "Accept-Language")
        return try await client.data(for: request)
    }

    /// Décode la liste JSON de /search.
    /// Utilisé par : search, tests de lecture.
    static func parseSearch(_ data: Data) throws -> [NominatimPlace] {
        try JSONDecoder().decode([NominatimPlace].self, from: data)
    }
}
