//
//  InstallProgressView.swift
//  NIKASIGN
//
//  Created by samara on 23.04.2025.
//

import SwiftUI
import IDeviceSwift
import NimbleViews

struct InstallProgressView: View {
	@State private var _isPulsing = false
	@State private var _hasCertificate: Bool = ServerInstaller.hasValidCertificates()

	var app: AppInfoPresentable
	@ObservedObject var viewModel: InstallerStatusViewModel
	/// Hands the signed app to another installer (SideStore, AltStore) through the share sheet.
	var onShare: (() -> Void)? = nil

	// MARK: Checklist

	/// One line of the checklist. Every state is derived from the real installation status.
	fileprivate struct Step: Identifiable {
		enum State {
			case pending, active, done, failed
		}

		let id: Int
		let title: String
		let detail: String
		let state: State
	}

	/// 0 packaging, 1 sending, 2 ready, 3 installing, 4 finished, -1 when the installation failed.
	private var _stage: Int {
		switch viewModel.status {
		case .none:
			return 0
		case .sendingManifest, .sendingPayload:
			return 1
		case .ready:
			return 2
		case .installing:
			return viewModel.installProgress >= 1 ? 4 : 3
		case .completed:
			return 4
		case .broken:
			return -1
		}
	}

	private var _steps: [Step] {
		let stage = _stage
		let usesServer = UserDefaults.standard.integer(forKey: "Feather.installationMethod") == 0
		let installDetail: String = stage >= 4
			? String.localized("Finished. Check your Home Screen.")
			: "\(Int(viewModel.installProgress * 100))%"

		var steps: [Step] = [
			Step(
				id: 0,
				title: String.localized("Packaging the signed app"),
				detail: String.localized("Creating the installable archive"),
				state: stage >= 1 ? .done : (stage == 0 ? .active : .pending)
			)
		]

		if usesServer {
			steps.append(Step(
				id: 1,
				title: String.localized("SSL certificate for the local server"),
				detail: _hasCertificate
					? String.localized("Valid certificate found")
					: String.localized("Missing or invalid. Use Share to install with SideStore or AltStore."),
				state: _hasCertificate ? (stage >= 1 ? .done : .pending) : .failed
			))
		}

		steps.append(Step(
			id: 2,
			title: String.localized("Starting the local server"),
			detail: String.localized("Serving the manifest and the app to the device"),
			state: stage >= 2 ? .done : (stage == 1 ? .active : .pending)
		))

		steps.append(Step(
			id: 3,
			title: String.localized("Install prompt"),
			detail: String.localized("Tap Install in the system prompt"),
			state: stage >= 3 ? .done : (stage == 2 ? .active : .pending)
		))

		steps.append(Step(
			id: 4,
			title: String.localized("Installing"),
			detail: installDetail,
			state: stage >= 4 ? .done : (stage == 3 ? .active : .pending)
		))

		steps.append(Step(
			id: 5,
			title: String.localized("Confirm on your Home Screen"),
			detail: String.localized("The app icon must appear there. Only then is the app installed."),
			state: .pending
		))

		return steps
	}

	// MARK: Body

	var body: some View {
		VStack(spacing: 18) {
			HStack(spacing: 14) {
				_appIcon()
					.scaleEffect(_isPulsing ? 0.85 : 0.81)
					.animation(
						.easeInOut(duration: 1.0).repeatForever(autoreverses: true),
						value: _isPulsing
					)
					.onAppear { _isPulsing = true }

				VStack(alignment: .leading, spacing: 4) {
					Text(app.name ?? "")
						.font(.headline)
						.lineLimit(1)
					Text("Version \(app.version ?? "")")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				Spacer(minLength: 0)
			}

			VStack(spacing: 0) {
				ForEach(_steps) { step in
					_stepRow(step)
					if step.id != _steps.last?.id {
						Divider().padding(.leading, 52)
					}
				}
			}
			.background(
				RoundedRectangle(cornerRadius: 18, style: .continuous)
					.fill(Color(uiColor: .secondarySystemGroupedBackground))
			)

			if let onShare = onShare {
				Button {
					onShare()
				} label: {
					Label(String.localized("Share to SideStore or AltStore"), systemImage: "square.and.arrow.up")
						.font(.headline)
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.borderedProminent)
				.tint(NikaTheme.blue)
				.controlSize(.large)
			}

			if case .broken(let error) = viewModel.status {
				Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
					.font(.footnote)
					.foregroundStyle(.red)
					.frame(maxWidth: .infinity, alignment: .leading)
			}
		}
		.padding(20)
	}

	private func _stepRow(_ step: Step) -> some View {
		HStack(spacing: 12) {
			Image(systemName: _symbol(step.state))
				.font(.system(size: 18, weight: .semibold))
				.foregroundStyle(_tint(step.state))
				.frame(width: 26)

			VStack(alignment: .leading, spacing: 2) {
				Text(step.title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text(step.detail)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 11)
	}

	private func _symbol(_ state: Step.State) -> String {
		switch state {
		case .pending: return "circle"
		case .active: return "arrow.triangle.2.circlepath"
		case .done: return "checkmark.circle.fill"
		case .failed: return "xmark.octagon.fill"
		}
	}

	private func _tint(_ state: Step.State) -> Color {
		switch state {
		case .pending: return .secondary
		case .active: return NikaTheme.blue
		case .done: return .green
		case .failed: return .red
		}
	}

	@ViewBuilder
	private func _appIcon() -> some View {
		ZStack {
			FRAppIconView(app: app)
				.opacity(0.2)
				.frame(width: 54, height: 54)
				.foregroundStyle(Color.black)

			FRAppIconView(app: app)
				.frame(width: 54, height: 54)
				.mask(
					ZStack {
						Circle().strokeBorder(Color.white, lineWidth: 4.5)
						PieShape(progress: viewModel.overallProgress)
							.scaleEffect(viewModel.isCompleted ? 2.2 : 1)
							.animation(.smooth, value: viewModel.isCompleted)
					}
				)
				.animation(.smooth, value: viewModel.overallProgress)
		}
	}

	struct PieShape: Shape {
		var progress: Double

		func path(in rect: CGRect) -> Path {
			var path = Path()
			let center = CGPoint(x: rect.midX, y: rect.midY)
			let radius = min(rect.width, rect.height) / 2
			let startAngle = Angle(degrees: -90)
			let endAngle = Angle(degrees: -90 + progress * 360)

			path.move(to: center)
			path.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
			path.closeSubpath()

			return path
		}

		var animatableData: Double {
			get { progress }
			set { progress = newValue }
		}
	}
}
