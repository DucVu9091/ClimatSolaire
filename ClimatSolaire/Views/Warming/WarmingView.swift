//
//  WarmingView.swift
//  ClimatSolaire
//
//  Created by tplocal on 07/12/2026.
//

import SwiftUI
import Charts
struct WarmingView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = WarmingViewModel()
    
    var body: some View {
            Group {
                if let place = appState.selectedPlace {
                    switch vm.state {
                    case .idle, .loading: ProgressView("Chargement…")
                    case .failed(let msg):
                        ContentUnavailableView { Text("Erreur") } description: { Text(msg) }
                          actions: { Button("Réessayer") { Task { await vm.load(place: place) } } }
                    case .loaded(let data, let trend):
                        VStack(alignment: .leading) {
                            Text("\(place.name) se réchauffe de \(trend, specifier: "%+.2f") °C par décennie.").font(.headline)
                            Chart(data) { LineMark(x: .value("Année", $0.year), y: .value("°C", $0.celsius)) }
                            Text("Source : NASA POWER (T2M)").font(.caption)
                        }.padding()
                    }
                } else {
                    ContentUnavailableView("Choisissez un lieu", systemImage: "mappin")
                }
            }
            .task(id: appState.selectedPlace) {
                if let p = appState.selectedPlace { await vm.load(place: p) }
            }
        }
}
