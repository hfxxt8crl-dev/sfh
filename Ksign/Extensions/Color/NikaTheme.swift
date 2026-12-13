//
//  NikaTheme.swift
//  NIKASIGN
//
//  Brand palette sampled from the NIKA SIGN logo.
//

import SwiftUI
import UIKit

enum NikaTheme {
    /// Neon blue of the "SIGN" wordmark. Used as the default accent colour.
    static let blue = Color(red: 0.0039, green: 0.5529, blue: 0.9804)
    static let uiBlue = UIColor(red: 0.0039, green: 0.5529, blue: 0.9804, alpha: 1)

    /// Bright cyan of the glow ring. Used sparingly for highlights.
    static let cyan = Color(red: 0.0941, green: 0.8784, blue: 1.0)

    /// Silver of the "NIKA" wordmark.
    static let silver = Color(red: 0.7529, green: 0.7843, blue: 0.8941)

    /// Tagline printed under the logo.
    static let tagline = "SIGN. INSTALL. EXPERIENCE."

    /// Background of the brand card: the logo's black fades into deep navy.
    static let heroFill = LinearGradient(
        colors: [Color.black, Color(red: 0.02, green: 0.07, blue: 0.18)],
        startPoint: .leading,
        endPoint: .trailing
    )
}
