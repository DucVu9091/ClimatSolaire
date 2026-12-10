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

/// Bandeau discret « Données issues du cache » affiché 1–2 s (exigence cache NASA POWER).
/// Utilisé par : WarmingView, SolarView, PaybackView (en overlay).
struct CacheBanner: View {
    var body: some View {
        Label("Données issues du cache", systemImage: "internaldrive")
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.thinMaterial, in: Capsule())
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}


/// Pile adaptative : côte à côte sur grand écran (iPad, iPhone en paysage large), l'une sous l'autre sinon.
/// Utilisé par : SolarView, PaybackView, FiresView (formulaire | résultats).
struct AdaptiveStack<First: View, Second: View>: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ViewBuilder let first: First
    @ViewBuilder let second: Second

    var body: some View {
        if sizeClass == .regular {
            HStack(alignment: .top, spacing: 24) {
                VStack(spacing: 16) { first }
                    .frame(maxWidth: 380)
                VStack(spacing: 16) { second }
            }
        } else {
            VStack(spacing: 16) {
                first
                second
            }
        }
    }
}

/// Carte « chiffre clé » (grand nombre + légende).
/// Utilisé par : SolarView, PaybackView, FiresView.
struct StatTile: View {
    let title: String
    let value: String
    var systemImage: String = "chart.bar"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}

