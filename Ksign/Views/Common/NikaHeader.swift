//
//  NikaHeader.swift
//  NIKASIGN
//

import SwiftUI

/// Brand header shown at the top of the main screens (Library, Files, App Store).
struct NikaHeader: View {
	let title: String
	let subtitle: String
	let symbol: String

	var body: some View {
		HStack(spacing: 14) {
			Image(systemName: symbol)
				.font(.system(size: 20, weight: .semibold))
				.foregroundStyle(.white)
				.frame(width: 46, height: 46)
				.background(
					RoundedRectangle(cornerRadius: 14, style: .continuous)
						.fill(LinearGradient(colors: [NikaTheme.cyan, NikaTheme.blue], startPoint: .topLeading, endPoint: .bottomTrailing))
				)
				.shadow(color: NikaTheme.blue.opacity(0.35), radius: 10, y: 4)

			VStack(alignment: .leading, spacing: 3) {
				Text(title)
					.font(.headline.weight(.bold))
					.foregroundStyle(NikaTheme.silver)
				Text(subtitle)
					.font(.caption)
					.foregroundStyle(NikaTheme.silver.opacity(0.7))
					.lineLimit(2)
			}
			Spacer(minLength: 0)
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.fill(NikaTheme.heroFill)
		)
		.overlay(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.stroke(NikaTheme.blue.opacity(0.3), lineWidth: 1)
		)
		.padding(.horizontal, 16)
		.padding(.vertical, 8)
	}
}
