//
//  CREService.swift
//  ClimatSolaire
//
//  Prix réglementé de l'électricité (tarif bleu, option Base) publié par la CRE — Fonctionnalité 3.
//  Source : jeu data.gouv.fr « Historique des tarifs réglementés de vente d'électricité pour les
//  consommateurs résidentiels », ressource « Option Base », lue via l'API tabulaire (JSON).
//
//  Le CSV d'origine utilise « ; » comme séparateur, la virgule décimale (« 0,2001 ») et des dates
//  « JJ/MM/AAAA » : parseCSV sait aussi le lire (et c'est testé), au cas où l'API tabulaire tombe.
//

import Foundation

struct CREService {

    private let client: any NetworkClient

    /// Utilisé par : PaybackViewModel ; tests avec MockNetworkClient.
    init(client: (any NetworkClient)? = nil) {
        self.client = client ?? URLSessionClient()
    }

    /// Prix TTC du kWh actuellement en vigueur (6 kVA). En cas d'échec réseau, renvoie la valeur
    /// de secours datée d'AppConfig (isFallback = true, signalé à l'utilisateur).
    /// Utilisé par : PaybackViewModel.load.
    func currentBasePrice(powerKVA: Int = EconomyDefaults.subscribedPowerKVA) async -> ElectricityTariff {
        do {
            guard let url = URL(string: AppConfig.creBaseTariffURL) else { throw URLError(.badURL) }
            let data = try await client.data(for: makeRequest(url))
            let rows = try Self.parseTabularJSON(data)
            guard let row = TariffCalc.currentBaseTariff(rows: rows, powerKVA: powerKVA) else { throw AppError.noData }
            return ElectricityTariff(pricePerKWh: row.variablePriceTTC, since: row.startDate, isFallback: false)
        } catch {
            return ElectricityTariff(pricePerKWh: EconomyDefaults.fallbackElectricityPrice,
                                     since: EconomyDefaults.fallbackElectricityPriceDate,
                                     isFallback: true)
        }
    }

    /// Lit la réponse JSON de l'API tabulaire → lignes de tarif (lignes incomplètes ignorées).
    /// Utilisé par : currentBasePrice, tests.
    static func parseTabularJSON(_ data: Data) throws -> [TariffRow] {
        let response = try JSONDecoder().decode(TabularResponse.self, from: data)
        return response.data.compactMap { row in
            guard let start = row.DATE_DEBUT,
                  let power = row.P_SOUSCRITE?.value,
                  let price = row.PART_VARIABLE_TTC?.value else { return nil }
            return TariffRow(startDate: start,
                             endDate: row.DATE_FIN,
                             subscribedPowerKVA: Int(power),
                             variablePriceTTC: price,
                             fixedPriceTTC: row.PART_FIXE_TTC?.value)
        }
    }

    /// Lit le CSV d'origine de la CRE : séparateur « ; », virgule décimale, en-tête sur la 1re ligne.
    /// Les colonnes sont retrouvées par leur NOM (robuste si l'ordre change).
    /// Utilisé par : tests (et solution de repli possible).
    static func parseCSV(_ text: String) -> [TariffRow] {
        let lines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
        guard let headerLine = lines.first else { return [] }
        let header = headerLine
            .replacingOccurrences(of: "\u{FEFF}", with: "")     // BOM éventuel
            .split(separator: ";", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \"")) }

        func index(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let iStart = index("DATE_DEBUT"),
              let iPower = index("P_SOUSCRITE"),
              let iPrice = index("PART_VARIABLE_TTC") else { return [] }
        let iEnd = index("DATE_FIN")
        let iFixed = index("PART_FIXE_TTC")

        return lines.dropFirst().compactMap { line in
            let cells = line.split(separator: ";", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \"")) }
            guard cells.count > max(iStart, iPower, iPrice),
                  let power = NumberParsing.double(from: cells[iPower]),
                  let price = NumberParsing.double(from: cells[iPrice]) else { return nil }
            let end = iEnd.flatMap { $0 < cells.count ? cells[$0] : nil }
            let fixed = iFixed.flatMap { $0 < cells.count ? NumberParsing.double(from: cells[$0]) : nil }
            return TariffRow(startDate: cells[iStart],
                             endDate: (end?.isEmpty ?? true) ? nil : end,
                             subscribedPowerKVA: Int(power),
                             variablePriceTTC: price,
                             fixedPriceTTC: fixed)
        }
    }
}
