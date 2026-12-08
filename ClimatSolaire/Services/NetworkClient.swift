//
//  NetworkClient.swift
//  ClimatSolaire
//  une couche qui telecharge les donnees sur Internet.
//  Created by tplocal on 08/12/2026.
//

/*
 - Le protocol NetworkClient est un contrat qui dit « je sais télécharger ». Les services (PowerService, NominatimService, FirmsService)
 dépendent de ce contrat, pas de URLSession directement.
 - URLSessionClient est la vraie implémentation. Elle appelle Internet et lève une erreur si le serveur ne répond pas avec un code 200.
 
 */
import Foundation
protocol NetworkClient {
    func data(for request: URLRequest) async throws -> Data
}

struct URLSessionClient: NetworkClient {
    func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

