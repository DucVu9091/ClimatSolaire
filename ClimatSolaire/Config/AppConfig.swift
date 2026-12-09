//
//  AppConfig.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//


import Foundation

// Constantes générales (réseau, URLs, identification de l'application).
// Utilisé par : tous les services (User-Agent, URLs de base).
enum AppConfig {

    // En-tête User-Agent envoyé à Nominatim (obligatoire d'après la politique d'usage OSM).
    static let userAgent = "ClimatSolaire/1.0 (student project; https://github.com/DucVu9091/ClimatSolaire)"

    // URL de base de l'API « point » de NASA POWER (Fonctionnalités 1 et 2).
    static let powerBaseURL = "https://power.larc.nasa.gov/api/temporal"

    // Première année disponible dans NASA POWER pour T2M (Fonctionnalité 1).
    static let powerFirstYear = 1981

    // URL de base de Nominatim (choix du lieu : recherche texte et appui long).
    static let nominatimBaseURL = "https://nominatim.openstreetmap.org"

    // Délai minimal entre deux requêtes Nominatim (1 requête par seconde au maximum).
    static let nominatimMinInterval: TimeInterval = 1.0

    // API tabulaire data.gouv.fr, ressource « Option Base » du jeu de données CRE
    // « Historique des tarifs réglementés de vente d'électricité pour les consommateurs résidentiels ».
    // Utilisé par : CREService (Fonctionnalité 3).
    static let creBaseTariffURL =
        "https://tabular-api.data.gouv.fr/api/resources/c13d05e5-9e55-4d03-bf7e-042a2ade7e49/data/?DATE_DEBUT__sort=desc&page_size=50"

    // URL de base de NASA FIRMS (Fonctionnalité 4).
    static let firmsBaseURL = "https://firms.modaps.eosdis.nasa.gov/api"

    // Nom de la clé FIRMS dans l'Info.plist (valeur injectée par Secrets.xcconfig).
    static let firmsInfoPlistKey = "FIRMS_MAP_KEY"
}

// Hypothèses du calcul de production solaire (Fonctionnalité 2).
// Utilisé par : SolarCalc, SolarViewModel, PaybackViewModel.
enum SolarDefaults {
    // Puissance crête proposée par défaut (kWc) : installation résidentielle typique.
    static let peakPowerKWc = 3.0

    // Rendement d'un module moderne (monocristallin) : 21 % → 0,21 kWc par m² de panneau.
    static let moduleEfficiency = 0.21

    // Ratio de performance (PR) : part de l'énergie « théorique » réellement livrée
    // après toutes les pertes (onduleur ~3 %, câbles ~2 %, température ~8 %, salissures/ombres ~5 %…).
    // Valeur usuelle 0,75 à 0,85 ; PVGIS utilise 14 % de pertes système par défaut.
    static let performanceRatio = 0.80

    // Facteur d'inclinaison : NASA POWER donne le rayonnement sur un plan HORIZONTAL.
    // Un toit orienté sud incliné à ~30° reçoit en France environ 10 à 15 % de plus sur l'année (ordre de grandeur PVGIS).
    static let tiltFactor = 1.10

    // Perte de production annuelle d'un panneau (dégradation), 0,5 %/an (garanties constructeurs usuelles).
    static let annualDegradation = 0.005
}

// Hypothèses économiques (Fonctionnalité 3).
// Utilisé par : PaybackCalc, PaybackViewModel, CREService (valeur de secours).
enum EconomyDefaults {

    // Prix du kWh TTC, tarif bleu option Base 6 kVA, en vigueur depuis le 1er août 2026 (CRE).
    // Valeur de SECOURS seulement : l'application télécharge le tarif en vigueur sur data.gouv.fr.
    static let fallbackElectricityPrice = 0.2001
    static let fallbackElectricityPriceDate = "01/08/2026"

    // Puissance souscrite utilisée pour choisir la ligne du tarif CRE (6 kVA, la plus courante).
    static let subscribedPowerKVA = 6

    // Tarif d'achat du surplus injecté, installations ≤ 9 kWc, arrêté du 1er juin 2026
    // (applicable aux demandes de raccordement depuis le 5 juin 2026). Source : photovoltaique.info.
    static let feedInTariff = 0.011
    static let feedInTariffDate = "05/06/2026"

    // Taux d'autoconsommation par défaut (part de la production consommée sur place).
    static let selfConsumptionRate = 0.50

    // Hausse annuelle supposée du prix de l'électricité (modifiable par l'utilisateur).
    static let annualPriceIncrease = 0.02

    // Durée d'étude pour le graphique des gains cumulés (durée de vie usuelle des panneaux).
    static let horizonYears = 30

    // Prix de référence d'une installation complète posée (€ TTC) selon sa puissance (kWc).
    // Ordres de grandeur 2026 (baromètres de devis, photovoltaique.info) centrés sur ~2 500 €/kWc
    // pour 3 kWc ; les petites installations coûtent plus cher par kWc, les grandes moins.
    // Interpolation linéaire entre ces points (voir PaybackCalc.referenceCost).
    static let referencePrices: [(kWc: Double, euros: Double)] = [
        (1.0, 3_200),
        (2.0, 5_400),
        (3.0, 7_500),
        (4.5, 10_300),
        (6.0, 12_900),
        (9.0, 18_000)
    ]
    static let referencePricesDate = "2026"
}

// Paramètres de la recherche de feux (Fonctionnalité 4).
// Utilisé par : FirmsService, FiresViewModel, GeoCalc.
enum FireDefaults {
    // Rayon par défaut du carré de recherche autour du lieu (km).
    static let radiusKm = 50.0

    // Nombre maximal de jours par requête « area » (documentation FIRMS : DAY_RANGE 1..5).
    static let maxDaysPerRequest = 5

    // Nombre de requêtes lancées en parallèle (respect du quota : 5 000 transactions / 10 min).
    static let maxParallelRequests = 4

    // Durée maximale d'une période (un été entier ≈ 92 jours).
    static let maxPeriodDays = 120

    // Nombre maximal de points affichés sur la carte (au-delà, la carte devient lente).
    static let maxMarkersOnMap = 1_500

    // Capteur utilisé : VIIRS sur Suomi-NPP (pixels de 375 m), en version archive (SP) ou quasi temps réel (NRT).
    static let archiveSource = "VIIRS_SNPP_SP"
    static let nearRealTimeSource = "VIIRS_SNPP_NRT"
}
