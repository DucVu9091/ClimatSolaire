//
//  AppError.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

import Foundation

// Erreurs métier levées par les services.
// Utilisé par : tous les services (throw) et tous les ViewModels (message via `userMessage(for:)`).
enum AppError: LocalizedError {
    case badStatus(Int)          // le serveur a répondu avec un code HTTP ≠ 2xx
    case noData                  // réponse vide ou sans la donnée attendue
    case decoding(String)        // JSON/CSV illisible
    case missingFirmsKey         // aucune MAP_KEY configurée
    case invalidFirmsKey         // FIRMS a refusé la clé
    case locationDenied          // l'utilisateur a refusé la localisation
    case locationUnavailable     // position introuvable

    // Texte affiché dans les écrans d'erreur.
    var errorDescription: String? {
        switch self {
        case .badStatus(let code):
            return "Le serveur a répondu avec une erreur (code \(code)). Réessayez dans un instant."
        case .noData:
            return "Aucune donnée n'est disponible pour ce lieu."
        case .decoding(let detail):
            return "La réponse du serveur est illisible (\(detail))."
        case .missingFirmsKey:
            return "Aucune clé NASA FIRMS (MAP_KEY) n'est configurée. Saisissez-la ci-dessous."
        case .invalidFirmsKey:
            return "La clé NASA FIRMS a été refusée. Vérifiez-la."
        case .locationDenied:
            return "La localisation est refusée. Autorisez-la dans Réglages, ou choisissez un lieu à la main."
        case .locationUnavailable:
            return "Impossible de déterminer votre position."
        }
    }

    // Transforme n'importe quelle erreur (réseau, décodage…) en message lisible.
    // Utilisé par : les blocs `catch` des ViewModels.
    static func userMessage(for error: Error) -> String {
        if let appError = error as? AppError {
            return appError.errorDescription ?? "Erreur inconnue."
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return "Pas de connexion Internet. Vérifiez le réseau puis réessayez."
            case .timedOut:
                return "Le serveur met trop de temps à répondre. Réessayez."
            default:
                return "Erreur réseau : \(urlError.localizedDescription)"
            }
        }
        if error is DecodingError {
            return "La réponse du serveur n'a pas le format attendu."
        }
        return error.localizedDescription
    }
}
