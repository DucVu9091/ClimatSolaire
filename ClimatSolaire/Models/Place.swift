//
//  Place.swift
//  ClimatSolaire
//  qui represente un lieu choisi par l'utilisateur et chaque models prend latitude et longtitude pour appeler Nasa power
//
//  Created by tplocal on 07/12/2026.
//
import Foundation
/// Un lieu : un nom lisible et des coordonnées GPS (degrés décimaux).
/// Utilisé par : AppState (lieu courant), FavoritesStore (favoris persistés),
/// tous les ViewModels (latitude/longitude envoyées aux API).
struct Place: Codable, Hashable, Identifiable {
    var name: String
    var latitude: Double
    var longitude: Double
    
    /// Identifiant calculé à partir des coordonnées arrondies : deux lieux au même endroit
    /// sont considérés comme identiques (utile pour ne pas ajouter deux fois un favori).
    var id: String {
        String(format: "%.4f,%.4f", latitude, longitude)
    }
    
    /// Texte « 47.9029° N, 1.9093° E » affiché sous le nom du lieu.
    /// Utilisé par : PlaceToolbar, FavoritesView, PlacePickerView.
    var coordinateText: String {
        let ns = latitude >= 0 ? "N" : "S"
        let ew = longitude >= 0 ? "E" : "O"
        return String(format: "%.4f° %@, %.4f° %@", abs(latitude), ns, abs(longitude), ew)
    }
}
