//
//  CapableReponse.swift
//  ClimatSolaire
//
//  Created by tplocal on 07/12/2026.
//

import Foundation
struct PowerResponse: Codable {
    struct Properties: Codable { let parameter: [String: [String: Double]] }
    let properties: Properties
}
struct YearTemperature: Identifiable, Hashable {
    var id: Int { year }
    let year: Int
    let celsius: Double
}

