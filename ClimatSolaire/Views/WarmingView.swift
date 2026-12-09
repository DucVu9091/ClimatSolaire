//
//  WarmingView.swift
//  ClimatSolaire
//
//  Created by tplocal on 07/12/2026.
//
/*
   Écran de la Fonctionnalité 1 : « de combien votre ville s'est-elle réchauffée depuis 1981 ? »
   Deux affichages au choix (bouton segmenté) : graphique Swift Charts ou cartes (une par année,
   plusieurs par ligne selon la largeur d'écran grâce à LazyVGrid adaptatif).
   La vue n'appelle ni le réseau ni les calculs : elle lit l'état du WarmingViewModel.
 
 */

import SwiftUI
import Charts
import Foundation

struct WarmingView: View {
    @Environment(AppState.self) private var appState
    @State private var wvm = WarmingViewModel()
    
    var body: some View {
            Group {
                if let place = appState.selectedPlace{
                    switch wvm.state{
                    case .rien, .chargement:
                        LoadingView(text: "Températures 1981 → aujourd'hui…")
                    case .erreur(let message):
                        ErrorView(message: message) { await wvm.load(place: place) }
                    case .chargementDeja(let data, _):
                        content(place: place, data: data)
                    }
                }
                else{
                    NoPlaceView()
                }
            }
            .task(id: appState.selectedPlace) {
                if let p = appState.selectedPlace { await wvm.load(place: p) }
            }
        }
    
    private func content(place: Place, data:[YearTemperature])-> some View{
        @Bindable var wvm = self.wvm
        return ScrollView{
            VStack(alignment: .leading, spacing: 16) {
                Text(wvm.answer(for: place.name))
                    .font(.title3.weight(.semibold))
                if let comparison = wvm.decadeComparison {
                    Text(comparison)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                Picker("Affichage", selection: $wvm.displayMode) {
                    ForEach(WarmingViewModel.DisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                
                switch wvm.displayMode {
                case .grap:
                    chart(data: data)
                case .cards:
                    cards(data: data)
                }
                
                SourceCaption(text: "Source : NASA POWER, température moyenne à 2 m (T2M), données mensuelles moyennées par année.")
            }
            .padding()
        }
    }
     

   
    
    
    
    // Courbe des moyennes annuelles + droite de tendance en pointillés.
    private func chart(data: [YearTemperature]) -> some View {
        Chart {
            ForEach(data) { item in
                LineMark(x: .value("Année", item.year),
                         y: .value("Température", item.celsius),
                         series: .value("Série", "Moyenne annuelle"))
                .foregroundStyle(.orange)
                PointMark(x: .value("Année", item.year),
                          y: .value("Température", item.celsius))
                .foregroundStyle(.orange)
                .symbolSize(18)
            }
            if let fit = wvm.trendLine, let first = data.first, let last = data.last {
                LineMark(x: .value("Année", first.year),
                         y: .value("Température", fit.value(at: first.year)),
                         series: .value("Série", "Tendance"))
                .foregroundStyle(.red)
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                LineMark(x: .value("Année", last.year),
                         y: .value("Température", fit.value(at: last.year)),
                         series: .value("Série", "Tendance"))
                .foregroundStyle(.red)
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let year = value.as(Int.self) {
                        Text(String(year))   // évite « 1 990 » avec séparateur de milliers
                    }
                }
            }
        }
        .chartYAxisLabel("°C")
        .frame(minHeight: 280)
        .accessibilityLabel("Graphique des températures moyennes annuelles avec droite de tendance")
    }
    
    
    // Rôle : affiche une carte par année, du bleu (plus froid que la moyenne) au rouge (plus chaud).
    // Utilisé par : content(), quand l'utilisateur choisit le mode « Cartes » (fonctionnalité 1, réchauffement).
    private func cards(data: [YearTemperature]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
            ForEach(data) { item in
                let anomaly = wvm.anomaly(of: item)
                VStack(spacing: 4) {
                    Text(String(item.year))
                        .font(.caption.weight(.semibold))
                    Text(String(format: "%.1f °C", item.celsius))
                        .font(.headline)
                    Text(String(format: "%+.1f", anomaly))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background((anomaly >= 0 ? Color.red : Color.blue).opacity(min(abs(anomaly) / 1.5, 1) * 0.35 + 0.05),
                            in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
    
    
}
