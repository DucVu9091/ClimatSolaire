//
//  CapableService.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

import Foundation
struct CapableService {
    private let client: any NetworkClient
    private let cache: CapableCache
    
    
    init(client: (any NetworkClient)? = nil, cache: CapableCache? = nil) {
        self.client = client ?? URLSessionClient()
        self.cache = cache ?? CapableCache.shared
    }
    
    // MARK: - Fonctionnalité 1

    /// Température moyenne de chaque année de 1981 à `endYear` au point (lat, lon).
    /// Si l'année `endYear` n'est pas encore publiée (erreur du serveur), on réessaie avec l'année d'avant.
    /// Utilisé par : WarmingViewModel.load.
    func yearlyTemperatures(lat: Double, lon: Double, endYear: Int) async throws -> Fetched<[YearTemperature]> {
        do {
            return try await yearlyTemperaturesOnce(lat: lat, lon: lon, endYear: endYear)
        } catch AppError.badStatus(let code) where (400..<500).contains(code) && endYear > AppConfig.powerFirstYear + 1 {
            return try await yearlyTemperaturesOnce(lat: lat, lon: lon, endYear: endYear - 1)
        }
    }

    /// Une seule tentative (sans repli) : construit l'URL, lit le cache ou le réseau, calcule les moyennes.
    private func yearlyTemperaturesOnce(lat: Double, lon: Double, endYear: Int) async throws -> Fetched<[YearTemperature]> {
        let url = try Self.url(temporal: "monthly", parameter: "T2M", lat: lat, lon: lon,
                               extra: [URLQueryItem(name: "start", value: String(AppConfig.powerFirstYear)),
                                       URLQueryItem(name: "end", value: String(endYear))])
        let fetched = try await fetchParameter("T2M", url: url)
        let years = Warming.annualMeans(fromMonthly: fetched.value)
        guard !years.isEmpty else { throw AppError.noData }
        return Fetched(value: years, fromCache: fetched.fromCache)
    }
    // MARK: - Fonctionnalité 2

    /// Ensoleillement moyen journalier de chaque mois (plan horizontal, ciel réel).
    /// Utilisé par : SolarViewModel.load, PaybackViewModel.load.
    func monthlyIrradiance(lat: Double, lon: Double) async throws -> Fetched<[MonthlyIrradiance]> {
        let url = try Self.url(temporal: "climatology", parameter: "ALLSKY_SFC_SW_DWN", lat: lat, lon: lon, extra: [])
        let fetched = try await fetchParameter("ALLSKY_SFC_SW_DWN", url: url)
        let months = Self.monthlyValues(fromClimatology: fetched.value)
        guard months.count == 12 else { throw AppError.noData }
        return Fetched(value: months, fromCache: fetched.fromCache)
    }

    // MARK: - Outils internes

    /// Lit d'abord le cache ; sinon télécharge, décode, puis enregistre la réponse brute.
    /// Utilisé par : yearlyTemperaturesOnce, monthlyIrradiance.
    private func fetchParameter(_ name: String, url: URL) async throws -> Fetched<[String: Double]> {
        let key = url.absoluteString
        if let cached = cache.data(for: key), let values = try? Self.decodeParameter(name, from: cached) {
            return Fetched(value: values, fromCache: true)
        }
        let data = try await client.data(for: makeRequest(url, timeout: 60))
        let values = try Self.decodeParameter(name, from: data)
        cache.store(data, for: key)
        return Fetched(value: values, fromCache: false)
    }

    /// Construit l'URL NASA POWER. Les coordonnées sont arrondies à 2 décimales : la grille
    /// de NASA POWER fait ~0,5°, donc cela ne change pas le résultat mais améliore le cache.
    /// Utilisé par : yearlyTemperaturesOnce, monthlyIrradiance, tests.
    static func url(temporal: String, parameter: String, lat: Double, lon: Double, extra: [URLQueryItem]) throws -> URL {
        var components = URLComponents(string: "\(AppConfig.powerBaseURL)/\(temporal)/point")
        components?.queryItems = [
            URLQueryItem(name: "parameters", value: parameter),
            URLQueryItem(name: "community", value: "RE"),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", lon)),
            URLQueryItem(name: "latitude", value: String(format: "%.2f", lat)),
            URLQueryItem(name: "format", value: "JSON")
        ] + extra
        guard let url = components?.url else { throw URLError(.badURL) }
        return url
    }

    /// Extrait le dictionnaire du paramètre demandé dans la réponse JSON.
    /// Utilisé par : fetchParameter, tests de lecture.
    static func decodeParameter(_ name: String, from data: Data) throws -> [String: Double] {
        let response = try JSONDecoder().decode(CapableReponse.self, from: data)
        guard let values = response.properties.parameter[name], !values.isEmpty else {
            throw AppError.noData
        }
        return values
    }

    /// Transforme { "JAN": 1.1, …, "DEC": 0.9, "ANN": 3.2 } en 12 MonthlyIrradiance (ANN ignoré, -999 ignorés).
    /// Utilisé par : monthlyIrradiance, tests.
    static func monthlyValues(fromClimatology values: [String: Double]) -> [MonthlyIrradiance] {
        let keys = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
        return keys.enumerated().compactMap { index, key in
            guard let value = values[key], value > Warming.fillValue + 1 else { return nil }
            return MonthlyIrradiance(month: index + 1, kWhPerM2PerDay: value)
        }
    }
}

