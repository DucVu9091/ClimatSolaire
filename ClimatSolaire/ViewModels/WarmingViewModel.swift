//
//  WarmingViewModel.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

import Observation
import Foundation
@Observable @MainActor
final class WarmingViewModel {
    enum State { case idle, loading, loaded([YearTemperature], Double), failed(String) }
    var state: State = .idle
    private let service: CapableService
    init(service: CapableService? = nil) {
        self.service = service ?? CapableService()
    }
    func load(place: Place) async {
        state = .loading
        do {
            let lastYear = Calendar.current.component(.year, from: .now) - 1
            let data = try await service.yearlyTemperatures(lat: place.latitude, lon: place.longitude, endYear: lastYear)
            state = .loaded(data, Warming.trendPerDecade(data))
        } catch { state = .failed(error.localizedDescription) }
    }
}
