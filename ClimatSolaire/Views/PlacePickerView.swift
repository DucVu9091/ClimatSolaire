//
//  PlacePickerView.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  Feuille de choix du lieu (partagé ensuite par les 4 fonctionnalités) :
//   1. recherche texte (adresse, ville, pays) → liste si plusieurs résultats ;
//   2. appui long sur la carte (Map dans un MapReader pour convertir le point touché en coordonnées) ;
//   3. bouton « Ma position » (Core Location, si l'utilisateur l'autorise).
//

import Foundation
import MapKit
import SwiftUI

struct PlacePickerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var vm = PlaceSearchViewModel()
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        @Bindable var vm = vm
        NavigationStack {
            VStack(spacing: 0) {
                searchBar(query: $vm.query)

                if let message = vm.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                        .padding(.bottom, 6)
                }

                if !vm.results.isEmpty {
                    resultsList
                        .frame(maxHeight: 260)
                }

                map
            }
            .navigationTitle("Choisir un lieu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .onAppear(perform: centerOnCurrentPlace)
        }
    }

    // MARK: - Sous-vues

    /// Champ de recherche + bouton « Ma position ». La recherche part à la validation (Entrée ou loupe).
    private func searchBar(query: Binding<String>) -> some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Ville, adresse ou pays", text: query)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await vm.search() } }
                Button {
                    Task { await vm.search() }
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.isBusy)
            }
            HStack {
                Button {
                    Task {
                        if let place = await vm.currentLocationPlace() {
                            choose(place)
                        }
                    }
                } label: {
                    Label("Ma position", systemImage: "location.fill")
                }
                .buttonStyle(.bordered)
                Spacer()
                if vm.isBusy {
                    ProgressView()
                }
            }
        }
        .padding()
    }

    /// Liste des lieux trouvés : un toucher choisit le lieu.
    private var resultsList: some View {
        List(vm.results) { result in
            Button {
                if let place = result.place {
                    choose(place)
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.place?.name ?? result.display_name)
                        .font(.headline)
                    Text(result.display_name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .foregroundStyle(.primary)
        }
        .listStyle(.plain)
    }

    /// Carte : appui long (0,5 s) → conversion du point écran en coordonnées avec MapReader.
    private var map: some View {
        MapReader { proxy in
            Map(position: $camera) {
                if let place = appState.selectedPlace {
                    Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
                }
            }
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.5)
                    .sequenced(before: DragGesture(minimumDistance: 0))
                    .onEnded { value in
                        guard case .second(true, let drag?) = value,
                              let coordinate = proxy.convert(drag.location, from: .local) else { return }
                        Task {
                            let place = await vm.place(atLatitude: coordinate.latitude, longitude: coordinate.longitude)
                            choose(place)
                        }
                    }
            )
            .overlay(alignment: .bottom) {
                Text("Appui long sur la carte pour choisir un point")
                    .font(.footnote)
                    .padding(8)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Actions

    /// Enregistre le lieu dans l'état partagé puis ferme la feuille.
    private func choose(_ place: Place) {
        appState.selectedPlace = place
        dismiss()
    }

    /// Centre la carte sur le lieu actuel (ou la France par défaut).
    private func centerOnCurrentPlace() {
        let center = appState.selectedPlace.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            ?? CLLocationCoordinate2D(latitude: 46.6, longitude: 2.4)
        let span = appState.selectedPlace == nil ? 9.0 : 1.0
        camera = .region(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)))
    }
}
