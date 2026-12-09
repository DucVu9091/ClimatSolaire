//
//  NetworkClient.swift
//  ClimatSolaire
//  une couche qui telecharge les donnees sur Internet.
//  Created by tplocal on 08/12/2026.
//

/*
 - Le protocol NetworkClient est un contrat qui dit « je sais télécharger ». Les services (CapableService, NominatimService, FirmsService) dépendent de ce contrat, pas de URLSession directement.
 - URLSessionClient est la vraie implémentation. Elle appelle Internet et lève une erreur si le serveur ne répond pas avec un code 200.
 
 */
import Foundation
protocol NetworkClient {
    func data(for request: URLRequest) async throws -> Data
}

// Implémentation réelle avec URLSession (async/await : ne bloque jamais l'interface).
// Utilisé par : les services, par défaut, quand aucun client n'est injecté.
struct URLSessionClient: NetworkClient {

    // Télécharge la réponse ; lève AppError.badStatus si le code HTTP n'est pas 2xx.
    func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw AppError.badStatus(http.statusCode)
        }
        return data
    }
}

// Fabrique une requête GET avec le User-Agent de l'application et un délai d'attente.
// Utilisé par : tous les services.
func makeRequest(_ url: URL, timeout: TimeInterval = 30) -> URLRequest {
    var request = URLRequest(url: url, timeoutInterval: timeout)
    request.setValue(AppConfig.userAgent, forHTTPHeaderField: "User-Agent")
    return request
}

