//
//  SolarView.swift
//  ClimatSolaire
//
//  Created by tplocal on 09/12/2026.
//  Écran de la Fonctionnalité 2 : production annuelle (et mois par mois) d'un toit solaire.
//  L'utilisateur saisit la puissance crête (kWc) OU la surface (m²) ; les hypothèses avancées
//  (PR, facteur d'inclinaison) sont modifiables. Le calcul est expliqué en bas d'écran.
//

import Charts
import Foundation
import SwiftUI

struct SolarView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = SolarViewModel()

    var body: some View {
        Group {
            if let place = appState.selectedPlace {
                switch vm.state {
                case .idle, .loading:
                    LoadingView(text: "Ensoleillement NASA POWER…")
                case .failed(let message):
                    ErrorView(message: message) { await vm.load(place: place) }
                case .loaded:
                    content
                }
            } else {
                NoPlaceView()
            }
        }
        .overlay(alignment: .top) {
            if vm.showCacheBanner { CacheBanner() }
        }
        .animation(.default, value: vm.showCacheBanner)
        .task(id: appState.selectedPlace) {
            if let place = appState.selectedPlace {
                await vm.load(place: place)
            }
        }
        .onAppear {
            vm.peakPowerInput = appState.peakPowerKWc
        }
        .onChange(of: vm.effectivePeakPower) { _, newValue in
            appState.peakPowerKWc = newValue   // partagé avec l'onglet Rentabilité
        }
    }

    private var content: some View {
        ScrollView {
            AdaptiveStack {
                form
            } second: {
                results
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Formulaire

    private var form: some View {
        @Bindable var vm = vm
        return VStack(alignment: .leading, spacing: 12) {
            Text("Votre installation").font(.headline)
            Picker("Saisie", selection: $vm.inputMode) {
                ForEach(SolarViewModel.InputMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            switch vm.inputMode {
            case .power:
                numberField("Puissance crête", value: $vm.peakPowerInput, unit: "kWc", step: 0.5, range: 0.5...36)
                Text(String(format: "Surface équivalente : %.1f m² (rendement %.0f %%)", vm.equivalentArea, SolarDefaults.moduleEfficiency * 100))
                    .font(.caption).foregroundStyle(.secondary)
            case .area:
                numberField("Surface de panneaux", value: $vm.areaInput, unit: "m²", step: 1, range: 2...200)
                Text(String(format: "Puissance crête : %.2f kWc", vm.effectivePeakPower))
                    .font(.caption).foregroundStyle(.secondary)
            }

            DisclosureGroup("Hypothèses avancées") {
                VStack(alignment: .leading) {
                    Text(String(format: "Ratio de performance (PR) : %.2f", vm.performanceRatio))
                    Slider(value: $vm.performanceRatio, in: 0.60...0.95, step: 0.01)
                    Text(String(format: "Facteur d'inclinaison du toit : %.2f", vm.tiltFactor))
                    Slider(value: $vm.tiltFactor, in: 0.80...1.25, step: 0.01)
                    Button("Valeurs par défaut") { vm.resetAssumptions() }
                        .font(.footnote)
                }
                .padding(.top, 6)
            }
        }
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    /// Champ numérique + Stepper (clavier décimal).
    private func numberField(_ title: String, value: Binding<Double>, unit: String, step: Double, range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField(title, value: value, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 70)
                .textFieldStyle(.roundedBorder)
            Text(unit)
            Stepper(title, value: value, in: range, step: step)
                .labelsHidden()
        }
    }

    // MARK: - Résultats

    @ViewBuilder
    private var results: some View {
        if let estimate = vm.estimate {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    StatTile(title: "Production par an",
                             value: "\(estimate.annualKWh.formatted(.number.precision(.fractionLength(0)))) kWh",
                             systemImage: "bolt.fill")
                    StatTile(title: "Par kWc installé",
                             value: "\(estimate.specificYield.formatted(.number.precision(.fractionLength(0)))) kWh",
                             systemImage: "sun.max")
                }

                Text("Production mois par mois").font(.headline)
                Chart(estimate.monthly) { month in
                    BarMark(x: .value("Mois", month.monthName),
                            y: .value("kWh", month.kWh))
                        .foregroundStyle(.yellow.gradient)
                }
                .chartYAxisLabel("kWh")
                .frame(minHeight: 220)

                DisclosureGroup("Comment est-ce calculé ?") {
                    Text("""
                    Production du mois = H × jours × F × Pc × PR.
                    • H : ensoleillement moyen reçu au sol (ciel réel, surface horizontale), \(String(format: "%.0f", estimate.annualIrradiationKWhPerM2)) kWh/m²/an ici.
                    • F : gain d'un toit incliné orienté sud par rapport à l'horizontale (\(String(format: "%.2f", vm.tiltFactor))).
                    • Pc : puissance crête (\(String(format: "%.2f", estimate.peakPowerKWc)) kWc). 1 kWc donne 1 kW sous 1 000 W/m².
                    • PR : ratio de performance (\(String(format: "%.2f", vm.performanceRatio))), qui regroupe les pertes (onduleur, câbles, chaleur, salissures).
                    Ordre de grandeur à comparer avec PVGIS : 1 000 à 1 400 kWh/kWc/an en France.
                    """)
                    .font(.footnote)
                    .padding(.top, 4)
                }

                SourceCaption(text: "Source : NASA POWER, ALLSKY_SFC_SW_DWN (climatologie mensuelle, kWh/m²/jour).")
            }
        }
    }
}
