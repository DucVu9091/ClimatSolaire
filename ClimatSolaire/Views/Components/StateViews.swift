//
//  StateViews.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  Petites vues réutilisées par les 4 écrans pour les états communs exigés par le sujet :
//  chargement, erreur avec « Réessayer », invitation à choisir un lieu, bandeau de cache, source citée.
//

import Foundation
import SwiftUI

//Utiliser pour WarmingView, SolarView, FiresView
struct LoadingView: View {
    var text = "Chargement…"

    var body: some View {
        ProgressView(text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
    }
}

//Utiliser pour les 4 ecrans
struct ErrorView: View {
    let message: String
    let retry: @MainActor @Sendable() async -> Void
    var body: some View {
        ContentUnavailableView {
            Label("Erreur", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Réessayer") {
                Task { await retry() }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}


// Invitation tant qu'aucun lieu n'est choisi, avec un bouton qui ouvre le choix du lieu.
// Utilisé par : les 4 écrans (appState.selectedPlace == nil).
struct NoPlaceView: View {
    @State private var showPicker = false

    var body: some View {
        ContentUnavailableView {
            Label("Choisissez un lieu", systemImage: "mappin.and.ellipse")
        } description: {
            Text("Recherchez une ville ou une adresse, faites un appui long sur la carte, ou utilisez votre position.")
        } actions: {
            Button("Choisir un lieu") { showPicker = true }
                .buttonStyle(.borderedProminent)
        }
        .sheet(isPresented: $showPicker) {
            //PlacePickerView()
        }
    }
}

// Mention de la source des données en bas d'écran (exigence : sources citées dans l'app).
// Utilisé par : les 4 écrans.
struct SourceCaption: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
