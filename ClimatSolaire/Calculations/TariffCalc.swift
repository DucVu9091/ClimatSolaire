//
//  TariffCalc.swift
//  ClimatSolaire
//
//  Choix PUR du tarif CRE en vigueur parmi les lignes de l'historique (Fonctionnalité 3).
//

import Foundation

enum TariffCalc {

    /// Lit une date CRE dans l'un des formats rencontrés : "2026-08-01" (API tabulaire) ou "01/08/2026" (CSV).
    /// Utilisé par : currentBaseTariff (tri), CREService (tests).
    static func parseDate(_ text: String?) -> Date? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Europe/Paris")
        for format in ["yyyy-MM-dd", "dd/MM/yyyy", "yyyy-MM-dd'T'HH:mm:ss"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) {
                return date
            }
        }
        return nil
    }

    /// Repère le tarif ACTUELLEMENT en vigueur pour une puissance souscrite :
    /// 1) on garde les lignes de cette puissance ;
    /// 2) en vigueur = DATE_FIN vide, ou DATE_FIN postérieure à aujourd'hui ;
    /// 3) s'il en reste plusieurs (ou aucune), on prend la DATE_DEBUT la plus récente.
    /// Utilisé par : CREService.currentBasePrice.
    static func currentBaseTariff(rows: [TariffRow], powerKVA: Int, today: Date = .now) -> TariffRow? {
        let samePower = rows.filter { $0.subscribedPowerKVA == powerKVA }
        let inForce = samePower.filter { row in
            guard let end = row.endDate, !end.isEmpty else { return true }
            guard let endDate = parseDate(end) else { return false }
            return endDate >= today
        }
        let candidates = inForce.isEmpty ? samePower : inForce
        return candidates.max { (parseDate($0.startDate) ?? .distantPast) < (parseDate($1.startDate) ?? .distantPast) }
    }
}
