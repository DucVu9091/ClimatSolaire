//
//  FiresView.swift
//  ClimatSolaire
//
//  Écran de la Fonctionnalité 4 : feux détectés par satellite (NASA FIRMS) autour du lieu.
//  Affiche le nombre de détections, leur position sur une carte (MapCircle, marqueurs légers),
//  le jour le plus actif, le feu le plus intense et un histogramme jour par jour.
//

import Charts
import Foundation
import MapKit
import SwiftUI

struct FiresView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = FiresViewModel()
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        Group {
            if let place = appState.selectedPlace {
                if vm.hasKey {
                    ScrollView {
                        AdaptiveStack {
                            controls(place: place)
                        } second: {
                            results(place: place)
                        }
                        .padding()
                    }
                } else {
                    keyForm
                }
            } else {
                NoPlaceView()
            }
        }
        .task(id: appState.selectedPlace) {
            if let place = appState.selectedPlace, vm.hasKey {
                await vm.loadIfNeeded(place: place)
            }
        }
        .onChange(of: vm.box) { _, newBox in
            if let newBox { camera = .region(newBox.region) }
        }
    }

    // MARK: - Saisie de la clé

    /// Formulaire affiché si aucune MAP_KEY n'est configurée (ni xcconfig, ni trousseau).
    private var keyForm: some View {
        @Bindable var vm = vm
        return Form {
            Section {
                Text("La recherche de feux utilise NASA FIRMS, qui demande une clé gratuite (MAP_KEY) reçue par e-mail.")
                Link("Obtenir une clé MAP_KEY", destination: URL(string: "https://firms.modaps.eosdis.nasa.gov/api/map_key/")!)
            }
            Section("Votre clé") {
                SecureField("MAP_KEY", text: $vm.keyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Enregistrer dans le trousseau") { vm.saveKey() }
                    .disabled(vm.keyInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if case .failed(let message) = vm.state {
                Section { Text(message).foregroundStyle(.red) }
            }
        }
    }

    // MARK: - Paramètres de recherche

    private func controls(place: Place) -> some View {
        @Bindable var vm = vm
        return VStack(alignment: .leading, spacing: 12) {
            Text("Période et zone").font(.headline)
            DatePicker("Du", selection: $vm.startDate, in: ...Date.now, displayedComponents: .date)
            DatePicker("Au", selection: $vm.endDate, in: ...Date.now, displayedComponents: .date)
            Button("Été 2026 (21 juin → 22 sept.)") { vm.selectSummer2026() }
                .font(.footnote)
            Stepper("Rayon : \(Int(vm.radiusKm)) km", value: $vm.radiusKm, in: 10...200, step: 10)
            Picker("Confiance", selection: $vm.confidence) {
                ForEach(ConfidenceFilter.allCases) { level in
                    Text(level.rawValue).tag(level)
                }
            }
            .pickerStyle(.segmented)

            if let periodError = vm.periodError {
                Text(periodError).font(.caption).foregroundStyle(.red)
            }
            Button {
                Task { await vm.load(place: place) }
            } label: {
                Label("Rechercher les feux", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(vm.periodError != nil || isLoading)

            Button("Changer de clé FIRMS") { vm.forgetKey() }
                .font(.caption)
        }
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var isLoading: Bool {
        if case .loading = vm.state { return true }
        return false
    }

    // MARK: - Résultats

    @ViewBuilder
    private func results(place: Place) -> some View {
        switch vm.state {
        case .idle:
            Text("Choisissez une période puis lancez la recherche.")
                .foregroundStyle(.secondary)
        case .loading:
            LoadingView(text: "Interrogation de NASA FIRMS…")
                .frame(minHeight: 200)
        case .failed(let message):
            ErrorView(message: message) { await vm.load(place: place) }
                .frame(minHeight: 260)
        case .loaded:
            loadedResults
        }
    }

    private var loadedResults: some View {
        let summary = vm.summary
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                StatTile(title: "Détections", value: "\(summary.count)", systemImage: "flame.fill")
                StatTile(title: "Jour le plus actif",
                         value: summary.busiestDay.map { "\($0.date.formatted(.dateTime.day().month(.abbreviated))) (\($0.count))" } ?? "—",
                         systemImage: "calendar")
            }
            if let strongest = summary.strongest {
                StatTile(title: "Feu le plus intense",
                         value: String(format: "%.1f MW le %@", strongest.frp, strongest.date),
                         systemImage: "thermometer.high")
            }
            Label("Une détection est un pixel chaud de 375 m vu par le satellite, pas un incendie : un même feu peut en produire des dizaines.",
                  systemImage: "exclamationmark.circle")
                .font(.caption)
                .foregroundStyle(.secondary)

            map
            if vm.filteredDetections.count > vm.mapDetections.count {
                Text("Carte limitée aux \(vm.mapDetections.count) détections les plus intenses.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            if !summary.perDay.isEmpty {
                Text("Détections par jour").font(.headline)
                Chart(summary.perDay) { day in
                    BarMark(x: .value("Jour", day.date, unit: .day),
                            y: .value("Détections", day.count))
                        .foregroundStyle(.red.gradient)
                }
                .frame(minHeight: 180)
            }

            SourceCaption(text: "Source : NASA FIRMS, VIIRS S-NPP 375 m (archive SP puis quasi temps réel NRT).")
        }
    }

    /// Carte : cadre de la zone interrogée + un petit cercle par détection (rapide même avec beaucoup de points).
    private var map: some View {
        Map(position: $camera) {
            if let box = vm.box {
                MapPolygon(coordinates: box.corners)
                    .foregroundStyle(.orange.opacity(0.05))
                    .stroke(.orange, lineWidth: 2)
            }
            ForEach(vm.mapDetections) { detection in
                MapCircle(center: CLLocationCoordinate2D(latitude: detection.latitude, longitude: detection.longitude),
                          radius: 400)
                    .foregroundStyle(.red.opacity(0.6))
            }
            if let place = appState.selectedPlace {
                Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
            }
        }
        .frame(minHeight: 320)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

/// Conversions BoundingBox → MapKit (affichage uniquement).
private extension BoundingBox {
    /// Région de carte qui englobe le rectangle.
    var region: MKCoordinateRegion {
        MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2),
                           span: MKCoordinateSpan(latitudeDelta: (north - south) * 1.15, longitudeDelta: (east - west) * 1.15))
    }

    /// Les 4 coins du rectangle (pour MapPolygon).
    var corners: [CLLocationCoordinate2D] {
        [CLLocationCoordinate2D(latitude: north, longitude: west),
         CLLocationCoordinate2D(latitude: north, longitude: east),
         CLLocationCoordinate2D(latitude: south, longitude: east),
         CLLocationCoordinate2D(latitude: south, longitude: west)]
    }
}
