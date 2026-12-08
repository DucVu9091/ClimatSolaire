//
//  Warming.swift
//  ClimatSolaire
//
//  Created by tplocal on 08/12/2026.
//

enum Warming {
    /// Pente de la droite des moindres carrés, en °C par décennie
    static func trendPerDecade(_ data: [YearTemperature]) -> Double {
        let n = Double(data.count); guard n > 1 else { return 0 }
        let xs = data.map { Double($0.year) }, ys = data.map(\.celsius)
        let mx = xs.reduce(0,+)/n, my = ys.reduce(0,+)/n
        let num = zip(xs, ys).map { ($0-mx)*($1-my) }.reduce(0,+)
        let den = xs.map { ($0-mx)*($0-mx) }.reduce(0,+)
        return num/den * 10
    }
}
