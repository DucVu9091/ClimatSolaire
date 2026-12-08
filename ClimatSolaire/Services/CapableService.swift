//
//  CapableService.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

import Foundation
struct CapableService {
    let client: NetworkClient
    init(client: NetworkClient = URLSessionClient()){
        self.client = client
    }
    func yearlyTemperatures(lat: Double, lon: Double, endYear: Int) async throws ->[YearTemperature]{
        var c = URLComponents(string: "https://power.larc.nasa.gov/api/temporal/monthly/point")!
        c.queryItems = [
            .init(name: "parameters", value: "T2M"), .init(name: "community", value: "RE"),
            .init(name: "latitude", value: "\(lat)"), .init(name: "longitude", value: "\(lon)"),
            .init(name: "start", value: "1981"), .init(name: "end", value: "\(endYear)"),
            .init(name: "format", value: "JSON")]
        let data = try await client.data(for: URLRequest(url: c.url!))
        return try Self.parse(data)
    }
    // static pour pouvoir le tester sans réseau
        static func parse(_ data: Data) throws -> [YearTemperature] {
            let r = try JSONDecoder().decode(PowerResponse.self, from: data)
            let t2m = r.properties.parameter["T2M"] ?? [:]
            return t2m.compactMap { key, value in
                guard key.hasSuffix("13"), value > -900, let y = Int(key.prefix(4)) else { return nil }
                return YearTemperature(year: y, celsius: value)   // -999 = donnée manquante
            }.sorted { $0.year < $1.year }
        }
}
