import SwiftUI
import Playgrounds
import Foundation
//Ecran racine: barre de navigation en bas donnant acces aux 4 fonctionnalites
struct ContentView: View {
    var body: some View {
        TabView {
            NavigationStack {
                WarmingView()
                    .placeToolbar()
            }
            .tabItem { Label("Réchauffement", systemImage: "thermometer.sun") }
            /*
             NavigationStack {
             SolarView()
             .placeToolbar()
             }
             .tabItem { Label("Production", systemImage: "sun.max") }
             
             NavigationStack {
             PaybackView()
             .placeToolbar()
             }
             .tabItem { Label("Rentabilité", systemImage: "eurosign.circle") }
             
             NavigationStack {
             FiresView()
             .placeToolbar()
             }
             .tabItem { Label("Feux", systemImage: "flame") }
             }
             */
        }
    }
}

    #Preview {
    ContentView().environment(AppState())
}
