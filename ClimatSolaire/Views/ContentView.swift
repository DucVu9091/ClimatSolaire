import SwiftUI
import Playgrounds

struct ContentView: View {
    var body: some View {
        WarmingView().tabItem{Label("Climat", systemImage: "thermometer.sun")}
    }
}

#Preview {
    ContentView().environment(AppState())
}
