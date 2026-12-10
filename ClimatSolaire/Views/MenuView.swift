//
//  MenuView.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  Menu ouvert par le bouton « hamburger » (SwiftUI n'a pas de tiroir latéral : on utilise une feuille).
//  Contient la gestion des favoris (ajout, suppression, sélection rapide) et l'accès aux sources.
//  La liste est persistée par FavoritesStore (UserDefaults).
//

import Foundation
import SwiftUI

struct MenuView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            List {
                currentPlaceSection
                favoritesSection
                Section("Informations") {
                    NavigationLink {
                        SourcesView()
                    } label: {
                        Label("Sources des données et méthodes", systemImage: "books.vertical")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Menu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showPicker) {
                PlacePickerView()
            }
        }
    }

    /// Lieu actuel + bouton ajouter/retirer des favoris + changer de lieu.
    private var currentPlaceSection: some View {
        Section("Lieu actuel") {
            if let place = appState.selectedPlace {
                VStack(alignment: .leading) {
                    Text(place.name).font(.headline)
                    Text(place.coordinateText).font(.caption).foregroundStyle(.secondary)
                }
                Button {
                    appState.favorites.toggle(place)
                } label: {
                    if appState.favorites.contains(place) {
                        Label("Retirer des favoris", systemImage: "star.slash")
                    } else {
                        Label("Ajouter aux favoris", systemImage: "star")
                    }
                }
            } else {
                Text("Aucun lieu choisi").foregroundStyle(.secondary)
            }
            Button {
                showPicker = true
            } label: {
                Label("Choisir un autre lieu", systemImage: "magnifyingglass")
            }
        }
    }

    /// Favoris : toucher = sélectionner ; balayer ou « Modifier » = supprimer.
    private var favoritesSection: some View {
        Section {
            if appState.favorites.places.isEmpty {
                Text("Aucun favori. Touchez l'étoile en haut d'un écran pour ajouter le lieu affiché.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(appState.favorites.places) { place in
                Button {
                    appState.selectedPlace = place
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(place.name).foregroundStyle(.primary)
                            Text(place.coordinateText).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if place.id == appState.selectedPlace?.id {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                    }
                }
            }
            .onDelete { offsets in
                appState.favorites.remove(atOffsets: offsets)
            }
        } header: {
            Text("Favoris")
        }
    }
}

