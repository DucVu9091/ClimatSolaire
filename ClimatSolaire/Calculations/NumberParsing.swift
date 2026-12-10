//
//  NumberParsing.swift
//  ClimatSolaire
//
//  Conversion de texte en nombre, tolérante au format français.
//  Piège signalé par le sujet : Double("0,1952") renvoie nil en Swift.
//

import Foundation

/// Fonctions pures de lecture de nombres.
/// Utilisé par : FlexibleDouble (JSON CRE), CREService.parseCSV (CSV CRE), FirmsService.parseCSV.
enum NumberParsing {

    /// Lit "0,1952", "0.1952", " 1 234,5 " ou "1\u{00A0}234,5" → Double. Renvoie nil si illisible.
    /// On enlève les espaces (y compris insécables), puis on remplace la virgule décimale par un point.
    static func double(from text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty else { return nil }
        return Double(cleaned)
    }
}
