//
//  AppstoreView.swift
//  NIKA SIGN
//
//  Created by Nagata Asami on 3/8/25.
//

import SwiftUI
import CoreData
import AltSourceKit
import NimbleViews

struct AppstoreView: View {
	@StateObject private var _viewModel = SourcesViewModel.shared

	@FetchRequest(
		entity: AltSource.entity(),
		sortDescriptors: [NSSortDescriptor(keyPath: \AltSource.name, ascending: true)],
		animation: .snappy
	) private var _sources: FetchedResults<AltSource>

	var body: some View {
		NavigationStack {
			SourceAppsView(fromAppStore: true, object: Array(_sources), viewModel: _viewModel)
				.safeAreaInset(edge: .top, spacing: 0) {
					NikaHeader(
						title: .localized("App Store"),
						subtitle: .localized("Apps from all your sources, ready to download and sign."),
						symbol: "bag.fill"
					)
				}
		}
		.task(id: Array(_sources)) {
			await _viewModel.fetchSources(_sources)
		}
	}
}
