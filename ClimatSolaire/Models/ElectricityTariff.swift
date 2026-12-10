//
//  ElectricityTariff.swift
//  ClimatSolaire
//
//  Modèles pour le tarif réglementé de l'électricité (CRE, option Base) — Fonctionnalité 3.
//
//  L'API tabulaire data.gouv.fr renvoie :
//  { "data": [ { "DATE_DEBUT": "…", "DATE_FIN": null, "P_SOUSCRITE": 6,
//                "PART_FIXE_TTC": 190.81, "PART_VARIABLE_TTC": 0.2001, … } ], "meta": {…} }
//  Les nombres peuvent arriver en nombre JSON ou en texte (« 0,2001 ») : FlexibleDouble gère les deux.
//

import Foundation

/// Une ligne du tableau CRE (une période × une puissance souscrite).
/// Utilisé par : CREService (lecture JSON et CSV), TariffCalc.currentBaseTariff.
struct TariffRow: Hashable {
    let startDate: String        // DATE_DEBUT tel que reçu (ex. « 2026-08-01 » ou « 01/08/2026 »)
    let endDate: String?         // DATE_FIN (nil ou vide = tarif toujours en vigueur)
    let subscribedPowerKVA: Int  // P_SOUSCRITE (3, 6, 9… kVA)
    let variablePriceTTC: Double // PART_VARIABLE_TTC (€/kWh)
    let fixedPriceTTC: Double?   // PART_FIXE_TTC (€/an)
}

/// Tarif retenu par l'application et sa provenance.
/// Utilisé par : CREService.currentBasePrice, PaybackViewModel, PaybackView (affichage de la source).
struct ElectricityTariff: Hashable {
    let pricePerKWh: Double
    let since: String
    let isFallback: Bool   // true = valeur de secours d'AppConfig (réseau indisponible)
}

/// Réponse JSON de l'API tabulaire.
/// Utilisé par : CREService.parseTabularJSON.
struct TabularResponse: Decodable {
    let data: [Row]

    struct Row: Decodable {
        let DATE_DEBUT: String?
        let DATE_FIN: String?
        let P_SOUSCRITE: FlexibleDouble?
        let PART_FIXE_TTC: FlexibleDouble?
        let PART_VARIABLE_TTC: FlexibleDouble?
    }
}

/// Nombre qui peut être écrit en JSON comme 0.2001, "0.2001" ou "0,2001".
/// Utilisé par : TabularResponse.Row.
struct FlexibleDouble: Decodable, Hashable {
    let value: Double?

    /// Essaie d'abord de lire un nombre JSON, sinon un texte converti avec NumberParsing (virgule française).
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = nil
        } else if let number = try? container.decode(Double.self) {
            value = number
        } else if let text = try? container.decode(String.self) {
            value = NumberParsing.double(from: text)
        } else {
            value = nil
        }
    }
}
