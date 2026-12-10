//
//  PaybackView.swift
//  ClimatSolaire
//
//  Écran de la Fonctionnalité 3 : en combien d'années l'installation est-elle amortie ?
//  Affiche le temps de retour, le gain annuel et un graphique des gains cumulés comparés au coût.
//  Toutes les hypothèses principales sont modifiables (devis, autoconsommation, hausse du prix…).
//

import Charts
import Foundation
import SwiftUI

struct PaybackView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = PaybackViewModel()

    var body: some View {
        Group {
            if let place = appState.selectedPlace {
                switch vm.state {
                case .idle, .loading:
                    LoadingView(text: "Ensoleillement et tarif CRE…")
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
                await vm.loadIfNeeded(place: place)
            }
        }
        .onAppear {
            vm.peakPowerKWc = appState.peakPowerKWc   // puissance choisie dans l'onglet Production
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

    // MARK: - Hypothèses

    private var form: some View {
        @Bindable var vm = vm
        return VStack(alignment: .leading, spacing: 12) {
            Text("Hypothèses").font(.headline)

            row("Puissance installée", value: String(format: "%.2f kWc", vm.peakPowerKWc))
            Text("Modifiable dans l'onglet Production.").font(.caption).foregroundStyle(.secondary)
            row("Production estimée", value: "\(vm.annualProduction.formatted(.number.precision(.fractionLength(0)))) kWh/an")

            Divider()
            Toggle("J'ai un devis", isOn: $vm.useCustomCost)
            if vm.useCustomCost {
                HStack {
                    Text("Montant du devis")
                    Spacer()
                    TextField("€", value: $vm.customCost, format: .number.precision(.fractionLength(0)))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                        .textFieldStyle(.roundedBorder)
                    Text("€")
                }
            } else {
                row("Prix de référence (\(EconomyDefaults.referencePricesDate))",
                    value: "\(vm.referenceCost.formatted(.number.precision(.fractionLength(0)))) €")
            }

            Divider()
            Text("Autoconsommation : \(Int((vm.selfConsumptionRate * 100).rounded())) %")
            Slider(value: $vm.selfConsumptionRate, in: 0...1, step: 0.05)
            Text("Part de la production consommée sur place. Le reste est vendu au tarif de rachat.")
                .font(.caption).foregroundStyle(.secondary)

            Text(String(format: "Hausse du prix de l'électricité : %.1f %% par an", vm.annualPriceIncrease * 100))
            Slider(value: $vm.annualPriceIncrease, in: 0...0.08, step: 0.005)

            HStack {
                Text("Prix du kWh (TTC)")
                Spacer()
                TextField("€/kWh", value: $vm.electricityPrice, format: .number.precision(.fractionLength(4)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                    .textFieldStyle(.roundedBorder)
                Text("€")
            }
            HStack {
                Text("Tarif de rachat")
                Spacer()
                TextField("€/kWh", value: $vm.feedInTariff, format: .number.precision(.fractionLength(3)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                    .textFieldStyle(.roundedBorder)
                Text("€")
            }
            Button("Valeurs par défaut") { vm.resetAssumptions() }
                .font(.footnote)
        }
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func row(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).bold()
        }
    }

    // MARK: - Résultats

    @ViewBuilder
    private var results: some View {
        if let result = vm.result {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    StatTile(title: "Temps de retour",
                             value: result.paybackYears.map { String(format: "%.1f ans", $0) } ?? "> \(EconomyDefaults.horizonYears) ans",
                             systemImage: "hourglass")
                    StatTile(title: "Gain la 1re année",
                             value: "\(result.firstYearGain.formatted(.number.precision(.fractionLength(0)))) €",
                             systemImage: "eurosign")
                }
                if let last = result.years.last {
                    Text("Gain cumulé sur \(last.year) ans : \(last.cumulativeGain.formatted(.number.precision(.fractionLength(0)))) € pour un coût de \(result.cost.formatted(.number.precision(.fractionLength(0)))) €.")
                        .font(.subheadline)
                }

                Text("Gains cumulés et coût de l'installation").font(.headline)
                Chart {
                    ForEach(result.years) { year in
                        AreaMark(x: .value("Année", Double(year.year)),
                                 y: .value("€", year.cumulativeGain))
                            .foregroundStyle(.green.opacity(0.25))
                        LineMark(x: .value("Année", Double(year.year)),
                                 y: .value("€", year.cumulativeGain))
                            .foregroundStyle(.green)
                    }
                    RuleMark(y: .value("Coût", result.cost))
                        .foregroundStyle(.red)
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Coût").font(.caption).foregroundStyle(.red)
                        }
                    if let payback = result.paybackYears {
                        RuleMark(x: .value("Retour", payback))
                            .foregroundStyle(.secondary)
                    }
                }
                .chartXAxisLabel("Années après l'installation")
                .chartYAxisLabel("€")
                .frame(minHeight: 240)

                tariffSource
            }
        }
    }

    /// Provenance des prix (avec avertissement si la valeur de secours est utilisée).
    @ViewBuilder
    private var tariffSource: some View {
        if let tariff = vm.tariff {
            if tariff.isFallback {
                Label("Tarif CRE indisponible : valeur de secours du \(tariff.since) utilisée.", systemImage: "wifi.exclamationmark")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            SourceCaption(text: "Prix du kWh : CRE, tarif bleu option Base \(EconomyDefaults.subscribedPowerKVA) kVA (en vigueur depuis \(tariff.since)). Rachat du surplus : \(String(format: "%.3f", EconomyDefaults.feedInTariff)) €/kWh (arrêté, depuis le \(EconomyDefaults.feedInTariffDate)). Prix des installations : valeurs de référence \(EconomyDefaults.referencePricesDate).")
        }
    }
}
