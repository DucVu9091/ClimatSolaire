# ClimatSolaire
## Projet Développement Nomade Natif (VU THE DUC - VU NGOC HAI)
## Framework et environmement 
- Framework: SwiftUI

## Compiler et lancer
- Choisir un simulateur iPhone (iOS 17+) puis **⌘R**. Tests unitaires : **⌘U**.

## Architecture (MVVM)

###  1. Réchauffement

- Température moyenne de chaque année de 1981 à la dernière année complète.
- **Mesure retenue : pente de la droite de tendance** (régression linéaire par moindres carrés), en **°C par décennie**. Justification : elle utilise toutes les années, elle est peu sensible à une année exceptionnelle (ex. 2022), et c'est l'unité des rapports du GIEC. Le réchauffement total affiché = pente × nombre d'années écoulées.
- Mesure complémentaire affichée : écart entre la moyenne des 10 dernières et des 10 premières années.


