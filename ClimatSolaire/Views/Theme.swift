//
//  Theme.swift
//  ClimatSolaire
//
//  Created by tplocal on 10/12/2026.
//

import SwiftUI

enum Theme {
    static let accent = Color(red: 0.96, green: 0.62, blue: 0.04)
    static let danger = Color(red: 0.94, green: 0.27, blue: 0.27)
    static let success = Color(red: 0.06, green: 0.73, blue: 0.51)

    static let background = LinearGradient(
        colors: [Color(red: 0.55, green: 0.80, blue: 0.98),
                 Color(red: 1.00, green: 0.85, blue: 0.65)],
        startPoint: .top, endPoint: .bottom)
}
