//
//  SourcesView.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

//  Sources des données et explication des méthodes de calcul (exigence : sources citées dans l'app ;
//  modèle de calcul expliqué « dans l'application ou le README »).
//

import Foundation
import SwiftUI

struct SourcesView: View {
    @State private var cacheCleared = false

    var body: some View {
        List {
            Section("Données") {
                source("NASA POWER — température T2M (mensuelle) et ensoleillement ALLSKY_SFC_SW_DWN (climatologie)",
                       url: "https://power.larc.nasa.gov/docs/services/api/")
                source("NASA FIRMS — feux actifs VIIRS S-NPP (API area, SP et NRT)",
                       url: "https://firms.modaps.eosdis.nasa.gov/api/area/")
                source("CRE / data.gouv.fr — tarif réglementé option Base (6 kVA)",
                       url: "https://www.data.gouv.fr/datasets/historique-des-tarifs-reglementes-de-vente-delectricite-pour-les-consommateurs-residentiels")
                source("photovoltaique.info — tarif d'achat du surplus (\(String(format: "%.3f", EconomyDefaults.feedInTariff)) €/kWh depuis le \(EconomyDefaults.feedInTariffDate))",
                       url: "https://www.photovoltaique.info/fr/tarifs-dachat-et-autoconsommation/tarifs-dachat/arrete-tarifaire-en-vigueur/")
                source("Nominatim / OpenStreetMap — géocodage (© OpenStreetMap contributors)",
                       url: "https://operations.osmfoundation.org/policies/nominatim/")
                source("PVGIS — simulateur européen pour vérifier les ordres de grandeur",
                       url: "https://re.jrc.ec.europa.eu/pvg_tools/fr/")
                Text("Fond de carte : Apple Plans (MapKit).")
                    .font(.footnote)
            }

            Section("Réchauffement") {
                Text("Moyenne annuelle de T2M (température à 2 m) fournie par NASA POWER. La mesure principale est la pente de la droite de tendance (moindres carrés), en °C par décennie : elle utilise toutes les années et est peu sensible à une année exceptionnelle. Le réchauffement total = pente × nombre d'années. On affiche aussi l'écart entre les 10 premières et les 10 dernières années.")
            }

            Section("Production solaire") {
                Text("E = H × jours × F × Pc × PR, mois par mois.\nH : ensoleillement moyen journalier reçu au sol, ciel réel, plan horizontal (kWh/m²/jour).\nF : gain d'un toit incliné orienté sud (≈ 1,10).\nPc : puissance crête (kWc) = surface × rendement du module (21 %).\nPR : ratio de performance (≈ 0,80 : onduleur, câbles, température, salissures).")
            }

            Section("Rentabilité") {
                Text("Gain annuel = production × [taux d'autoconsommation × prix du kWh + (1 − taux) × tarif de rachat]. Le prix du kWh augmente chaque année (hypothèse modifiable), la production baisse de 0,5 %/an. Le temps de retour est l'année où les gains cumulés dépassent le coût de l'installation.")
            }

            Section("Feux") {
                Text("Une détection est un pixel « chaud » de 375 m vu par le satellite, pas un incendie : un même feu peut produire des dizaines de détections. Les requêtes couvrent 5 jours au maximum, elles sont lancées en parallèle sur une zone carrée autour du lieu.")
            }

            Section("Cache") {
                Button(cacheCleared ? "Cache vidé" : "Vider le cache NASA POWER", role: .destructive) {
                    CapableCache.shared.clear()
                    cacheCleared = true
                }
                .disabled(cacheCleared)
            }
        }
        .navigationTitle("Sources et méthodes")
    }

    /// Ligne cliquable vers la documentation d'une source.
    private func source(_ title: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Label(title, systemImage: "link")
        }
    }
}
