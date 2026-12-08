//
//  Place.swift
//  ClimatSolaire
//  qui represente un lieu choisi par l'utilisateur et chaque models prend latitude et longtitude pour appeler Nasa power
//
//  Created by tplocal on 07/12/2026.
//
import Foundation
struct Place: Codable, Hashable, Identifiable {
    var id: String { "\(latitude),\(longitude)" }
    let name: String
    let latitude: Double
    let longitude: Double
}
