//
//  PlaceToolbar.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//
//  Barre d'outils commune aux 4 onglets :
//   - à gauche, le bouton « hamburger » qui ouvre le menu (favoris, sources) ;
//   - au centre, le lieu choisi (toucher → changer de lieu) ;
//   - à droite, l'étoile pour ajouter/retirer le lieu des favoris.
//

import Foundation
import SwiftUI

struct PlaceToolbar: ViewModifier {
    @Environment(AppState.self) private var appState
    @State private var showMenu = false
    @State private var showPicker = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showMenu = true
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                    .accessibilityLabel("Menu : favoris et sources")
                }
                ToolbarItem(placement: .principal) {
                    Button {
                        showPicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "mappin.and.ellipse")
                            Text(appState.selectedPlace?.name ?? "Choisir un lieu")
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.caption)
                        }
                        .font(.headline)
                    }
                    .accessibilityLabel("Changer de lieu")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if let place = appState.selectedPlace {
                        let isFavorite = appState.favorites.contains(place)
                        Button {
                            appState.favorites.toggle(place)
                        } label: {
                            Image(systemName: isFavorite ? "star.fill" : "star")
                        }
                        .accessibilityLabel(isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showMenu) {
                MenuView()
            }
            .sheet(isPresented: $showPicker) {
                PlacePickerView()
            }
    }
}

extension View {
    // Ajoute la barre d'outils commune (raccourci : `.placeToolbar()`).
    // Utilisé par : WarmingView, SolarView, PaybackView, FiresView.
    func placeToolbar() -> some View {
        modifier(PlaceToolbar())
    }
}
