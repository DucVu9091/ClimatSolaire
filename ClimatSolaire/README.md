# ClimatSolaire

Application iOS native (SwiftUI) qui répond à quatre questions pour n'importe quel lieu :

1. **Réchauffement** : de combien ce lieu s'est-il réchauffé depuis 1981 ?
2. **Production** : combien produiraient des panneaux solaires sur un toit à cet endroit ?
3. **Rentabilité** : en combien d'années l'installation serait-elle amortie ?
4. **Feux** : combien de départs de feux les satellites y ont-ils détectés sur une période ?

Projet du module Développement Nomade Natif, Master 2, Université d'Orléans (binôme : _NOM 1_, _NOM 2_).

## Framework et environnement

| | |
|---|---|
| Framework | **SwiftUI** (Swift) |
| IDE | Xcode 16 ou plus récent (testé avec Xcode _VERSION_) |
| iOS minimum | **iOS 17.0** (`@Observable`, Swift Charts, `MapReader`, `ContentUnavailableView`) |
| Appareils | iPhone ; iPad (mise en page adaptée : formulaire et résultats côte à côte) |
| Bibliothèques externes | **aucune** : uniquement les frameworks Apple (SwiftUI, Charts, MapKit, CoreLocation, Observation, Security, Testing) |

## Compiler et lancer

1. Cloner le dépôt puis ouvrir `ClimatSolaire.xcodeproj`.
2. **Clé NASA FIRMS** (gratuite, reçue par e-mail sur <https://firms.modaps.eosdis.nasa.gov/api/map_key/>). Deux possibilités :
   - **fichier de configuration** : copier `ClimatSolaire/Config/Secrets.xcconfig.example` en `Secrets.xcconfig` et y écrire `FIRMS_MAP_KEY = votre_cle`. Ce fichier est exclu par `.gitignore`. Le projet le déclare comme configuration (Project › Info › Configurations) et l'Info.plist contient `FIRMS_MAP_KEY = $(FIRMS_MAP_KEY)` ;
   - **dans l'application** : onglet Feux, saisir la clé ; elle est rangée dans le trousseau iOS (Keychain).
   Aucune clé n'est écrite dans le dépôt Git.
3. Choisir un simulateur iPhone (iOS 17+) puis **⌘R**. Tests unitaires : **⌘U**.

## Architecture (MVVM)

```
App/           MyApp (@main), AppState (lieu partagé, favoris, puissance choisie)
Config/        AppConfig : TOUTES les constantes datées et sourcées (enum sans cas + static let)
Models/        structs Codable/Decodable typées (Place, PowerResponse, YearTemperature, TariffRow, FireDetection…)
Services/      accès réseau isolé par API : CapableService (NASA POWER + cache), NominatimService,
               CREService, FirmsService ; NetworkClient (protocole injectable), PowerCache,
               FavoritesStore (UserDefaults), LocationService (Core Location), FirmsKeyStore (Keychain)
Calculations/  fonctions PURES (aucun import SwiftUI, aucun réseau) : Warming, SolarCalc,
               PaybackCalc, TariffCalc, GeoCalc, FireStats, NumberParsing
ViewModels/    classes @Observable : état (idle / loading / loaded / failed) observé par les vues
Views/         SwiftUI uniquement : aucun appel réseau, aucun calcul
Tests/         Swift Testing : calculs + lecture des réponses API avec un faux NetworkClient
```

Flux d'une donnée : **Vue** → (`.task(id: lieu)`) → **ViewModel** → **Service** (`async/await`) → **Modèle** typé → **Calcul** pur → état du ViewModel → **Vue**.

- Le lieu choisi est un objet `@Observable` (`AppState`) injecté par `.environment(…)` : il est partagé par les 4 onglets et mémorisé au prochain lancement.
- Les services reçoivent un `NetworkClient` par injection : en test, `MockNetworkClient` renvoie des réponses enregistrées (aucun appel réseau réel).
- Chaque écran affiche un indicateur de chargement, un message d'erreur clair avec **Réessayer**, et une invitation tant qu'aucun lieu n'est choisi.

## API utilisées

| Donnée | API | Détails |
|---|---|---|
| Température T2M | NASA POWER, `temporal/monthly/point` | JSON, sans clé. La temporalité **mensuelle** fournit directement la moyenne annuelle (clé `AAAA13`) : ~600 valeurs au lieu de ~16 000 en journalier. Clés dynamiques décodées en `[String: Double]`, valeur manquante `-999`. |
| Ensoleillement | NASA POWER, `temporal/climatology/point`, paramètre `ALLSKY_SFC_SW_DWN` | Rayonnement global reçu au sol, **ciel réel** (all sky, nuages compris), **plan horizontal**, en **kWh/m²/jour**, moyenne de chaque mois sur la période de climatologie. |
| Prix de l'électricité | CRE via l'API tabulaire data.gouv.fr (ressource « Option Base » du jeu « Historique des tarifs réglementés de vente d'électricité pour les consommateurs résidentiels ») | JSON. Le CSV d'origine utilise `;`, la virgule décimale et des dates `JJ/MM/AAAA` : `CREService.parseCSV` sait aussi le lire (testé). Tarif en vigueur = ligne de la puissance 6 kVA dont `DATE_FIN` est vide. |
| Feux actifs | NASA FIRMS, `api/area/csv/…` et `api/data_availability/csv/…` | CSV, clé MAP_KEY. Capteur VIIRS S-NPP (375 m). |
| Géocodage | Nominatim (OpenStreetMap), `/search` et `/reverse` | JSON. User-Agent identifiant l'application, **1 requête/s** au maximum (actor `RequestThrottle`), recherche seulement à la validation (pas à chaque frappe). |
| Fond de carte | MapKit (vue `Map` d'Apple) | Sans clé, mentions légales affichées par MapKit. |

### Cache NASA POWER

Les réponses NASA POWER sont gardées en mémoire (`NSCache`) et sur disque (dossier `Caches`). Une requête déjà faite (même paramètre, mêmes coordonnées arrondies à 0,01°) est lue dans le cache, et un bandeau « Données issues du cache » s'affiche 2 secondes. Le cache peut être vidé depuis Menu › Sources et méthodes.

## Hypothèses de calcul

Toutes les constantes sont dans `Config/AppConfig.swift`.

### 1. Réchauffement

- Température moyenne de chaque année de 1981 à la dernière année complète.
- **Mesure retenue : pente de la droite de tendance** (régression linéaire par moindres carrés), en **°C par décennie**. Justification : elle utilise toutes les années, elle est peu sensible à une année exceptionnelle (ex. 2022), et c'est l'unité des rapports du GIEC. Le réchauffement total affiché = pente × nombre d'années écoulées.
- Mesure complémentaire affichée : écart entre la moyenne des 10 dernières et des 10 premières années.

### 2. Production solaire

Pour chaque mois : **E = H × jours × F × Pc × PR**

| Grandeur | Valeur | Justification |
|---|---|---|
| H | NASA POWER `ALLSKY_SFC_SW_DWN` | kWh/m²/jour, ciel réel, plan horizontal |
| F (facteur d'inclinaison) | 1,10 (réglable 0,80–1,25) | un toit orienté sud incliné ~30° reçoit en France ~10–15 % de plus qu'une surface horizontale (ordre de grandeur PVGIS) |
| Pc (puissance crête) | saisie en kWc, ou surface × 0,21 | 1 kWc produit 1 kW sous 1 000 W/m² ; rendement d'un module monocristallin moderne ≈ 21 % |
| PR (ratio de performance) | 0,80 (réglable 0,60–0,95) | pertes onduleur (~3 %), câbles (~2 %), température (~8 %), salissures et ombres (~5 %) ; PVGIS utilise 14 % de pertes système par défaut |

Vérification : à Orléans on obtient de l'ordre de 1 050–1 150 kWh/kWc/an, cohérent avec PVGIS (_à compléter avec votre propre comparaison PVGIS : valeur PVGIS pour 1 kWc, 30°, sud_).

### 3. Rentabilité

Pour chaque année n (horizon 30 ans) :

- production_n = production_1 × (1 − 0,5 %)^(n−1) (dégradation des panneaux) ;
- prix_n = prix_1 × (1 + hausse)^(n−1), hausse par défaut **2 %/an** (modifiable) ;
- gain_n = production_n × [ τ × prix_n + (1 − τ) × tarif de rachat ], avec τ = taux d'autoconsommation (défaut **50 %**, modifiable) ;
- temps de retour = moment où la somme des gains atteint le coût (interpolé dans l'année).

| Donnée | Valeur | Source et date |
|---|---|---|
| Prix du kWh | téléchargé ; secours **0,2001 €/kWh TTC** | CRE, tarif bleu option Base 6 kVA, en vigueur depuis le 1er août 2026 |
| Tarif de rachat du surplus | **0,011 €/kWh** (modifiable) | arrêté du 1er juin 2026, installations ≤ 9 kWc, demandes de raccordement à partir du 5 juin 2026 (photovoltaique.info). La prime à l'autoconsommation est supprimée pour ces demandes, elle n'est donc pas comptée. |
| Prix de l'installation | interpolation linéaire : 1 kWc 3 200 € ; 2 kWc 5 400 € ; **3 kWc 7 500 €** ; 4,5 kWc 10 300 € ; 6 kWc 12 900 € ; 9 kWc 18 000 € | ordres de grandeur 2026, centrés sur ~2 500 €/kWc pour 3 kWc (baromètres de devis, photovoltaique.info). Remplaçable par le montant du devis de l'utilisateur. |
| Non pris en compte | remplacement de l'onduleur (~1 000 € vers 10–15 ans), entretien, coût du raccordement, fiscalité, actualisation financière | simplification assumée |

### 4. Feux

- Zone : carré de ± R km autour du lieu (R = 50 km par défaut, réglable). 1° de latitude ≈ 111,32 km ; 1° de longitude ≈ 111,32 × cos(latitude) km (≈ 74 km à Lille, 111 km à l'équateur).
- Une requête « area » couvre **5 jours au maximum** : la période (jusqu'à 120 jours, ex. un été entier) est découpée en tranches de 5 jours, lancées **en parallèle** par paquets de 4 (`TaskGroup`), ce qui respecte le quota de 5 000 transactions / 10 minutes.
- Source choisie avec `data_availability` : archive **VIIRS_SNPP_SP** jusqu'à sa dernière date couverte, puis quasi temps réel **VIIRS_SNPP_NRT**.
- Une **détection** est un pixel chaud de 375 m, **pas un incendie** : un même feu peut produire des dizaines de détections (indiqué dans l'application).
- Affichage : nombre de détections, jour le plus actif, détection la plus intense (FRP, en MW), histogramme jour par jour, filtre de confiance (bonus). Carte avec `MapCircle` (marqueurs légers), limitée aux 1 500 détections les plus intenses.

## Tests unitaires

`Tests/` (Swift Testing, ⌘U), sans réseau :

- calculs : tendance, réchauffement total, écart de décennies, moyennes annuelles depuis le mensuel, production, surface ↔ puissance, interpolation du prix, gain annuel, temps de retour, rectangle géographique (équateur, 60° N), découpage en tranches de 5 jours, répartition SP/NRT, statistiques des feux ;
- lecture des API : JSON NASA POWER (mensuel et climatologie) + cache, CSV et JSON CRE (virgule décimale « 0,1952 »), CSV FIRMS (dont clé refusée), data_availability, Nominatim ;
- persistance des favoris.

## Usage des outils d'IA

_Indiquez ici honnêtement quelles parties ont été générées ou aidées par une IA, et comment vous les avez vérifiées et comprises._
