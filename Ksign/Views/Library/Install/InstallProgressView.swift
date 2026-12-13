//
//  InstallProgressView.swift
//  NIKASIGN
//
//  Created by samara on 23.04.2025.
//

import SwiftUI
import UniformTypeIdentifiers
import IDeviceSwift
import NimbleViews

struct InstallProgressView: View {
	@State private var _isPulsing = false
	@State private var _hasCertificate: Bool = ServerInstaller.hasValidCertificates()
	@State private var _hasPairing: Bool = FileManager.default.fileExists(atPath: HeartbeatManager.pairingFile())
	@State private var _lastStage: Int = 0
	@State private var _showImporter = false

	var app: AppInfoPresentable
	@ObservedObject var viewModel: InstallerStatusViewModel
	/// Hands the signed app to SideStore or AltStore through the share sheet.
	var onShare: (() -> Void)? = nil
	/// Runs the install again, for example after a pairing file was imported.
	var onRetry: (() -> Void)? = nil

	// MARK: Model

	/// One line of the checklist. Its state comes from the real installation status.
	fileprivate struct Step: Identifiable {
		enum State {
			case pending, active, done, failed
		}

		let id: Int
		let title: String
		let detail: String
		let state: State
	}

	/// Position in the flow: 0 packaging, 1 preparing, 2 ready, 3 sending or installing, 4 finished.
	/// Returns nil for a failure, so the last known position is kept.
	private static func _stage(of status: InstallerStatusViewModel.InstallerStatus, progress: Double) -> Int? {
		switch status {
		case .none:
			return 0
		case .sendingManifest:
			return 1
		case .ready:
			return 2
		case .sendingPayload:
			return 3
		case .installing:
			return progress >= 1 ? 4 : 3
		case .completed:
			return 4
		case .broken:
			return nil
		}
	}

	private var _usesDevice: Bool {
		UserDefaults.standard.integer(forKey: "Feather.installationMethod") == 1
	}

	private var _isBroken: Bool {
		if case .broken = viewModel.status { return true }
		return false
	}

	private var _failure: Error? {
		if case .broken(let error) = viewModel.status { return error }
		return nil
	}

	/// Live position, or the last known one when the install failed.
	private var _currentStage: Int {
		Self._stage(of: viewModel.status, progress: viewModel.installProgress) ?? _lastStage
	}

	private var _checklist: [Step] {
		let stage = _currentStage
		let packagingState: Step.State = stage >= 1 ? .done : (stage == 0 && !_isBroken ? .active : .pending)

		var steps: [Step]
		if _usesDevice {
			steps = [
				Step(
					id: 0,
					title: String.localized("Packaging the signed app"),
					detail: String.localized("Creating the installable archive"),
					state: packagingState
				),
				Step(
					id: 1,
					title: String.localized("Pairing file"),
					detail: _hasPairing ? String.localized("Pairing file found") : String.localized("Missing. Import it to continue."),
					state: _hasPairing ? .done : .failed
				),
				Step(
					id: 2,
					title: String.localized("Connecting and installing"),
					detail: String.localized("Sending the app to this iPad"),
					state: stage >= 4 ? .done : (stage == 3 ? .active : .pending)
				),
				Step(
					id: 3,
					title: String.localized("Confirm on your Home Screen"),
					detail: String.localized("The app icon must appear there. Only then is the app installed."),
					state: .pending
				)
			]
		} else {
			steps = [
				Step(
					id: 0,
					title: String.localized("Packaging the signed app"),
					detail: String.localized("Creating the installable archive"),
					state: packagingState
				),
				Step(
					id: 1,
					title: String.localized("SSL certificate for the local server"),
					detail: _hasCertificate ? String.localized("Valid certificate found") : String.localized("Missing or invalid. Use Share to install with SideStore or AltStore."),
					state: _hasCertificate ? .done : .failed
				),
				Step(
					id: 2,
					title: String.localized("Local server"),
					detail: String.localized("Serving the manifest and the app to the device"),
					state: stage >= 2 ? .done : (stage == 1 ? .active : .pending)
				),
				Step(
					id: 3,
					title: String.localized("Install prompt"),
					detail: String.localized("Tap Install in the system prompt"),
					state: stage >= 3 ? .done : (stage == 2 ? .active : .pending)
				),
				Step(
					id: 4,
					title: String.localized("Installing"),
					detail: stage >= 4 ? String.localized("Finished. Check your Home Screen.") : "\(Int(viewModel.installProgress * 100))%",
					state: stage >= 4 ? .done : (stage == 3 ? .active : .pending)
				),
				Step(
					id: 5,
					title: String.localized("Confirm on your Home Screen"),
					detail: String.localized("The app icon must appear there. Only then is the app installed."),
					state: .pending
				)
			]
		}

		// When the install stopped without a failed step of its own, the first unfinished step failed.
		guard _isBroken, !steps.contains(where: { $0.state == .failed }) else {
			return steps
		}
		if let index = steps.firstIndex(where: { $0.state == .active || $0.state == .pending }) {
			let old = steps[index]
			steps[index] = Step(id: old.id, title: old.title, detail: old.detail, state: .failed)
		}
		return steps
	}

	// MARK: Body

	var body: some View {
		VStack(spacing: 20) {
			_header
			_progressSection
			_checklistCard
			if _isBroken {
				_errorCard
			}
			_actions
		}
		.padding(20)
		.onReceive(viewModel.$status) { status in
			if let stage = Self._stage(of: status, progress: viewModel.installProgress) {
				_lastStage = stage
			}
		}
		.fileImporter(
			isPresented: $_showImporter,
			allowedContentTypes: [.data, .propertyList, .mobiledevicepairing]
		) { result in
			_importPairing(result)
		}
	}

	private var _header: some View {
		HStack(spacing: 14) {
			_appIcon()
				.scaleEffect(_isPulsing && !_isBroken ? 0.9 : 0.84)
				.animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: _isPulsing)
				.onAppear { _isPulsing = true }

			VStack(alignment: .leading, spacing: 4) {
				Text(app.name ?? "")
					.font(.title3.weight(.bold))
					.lineLimit(1)
				Text(_headline)
					.font(.subheadline)
					.foregroundStyle(_isBroken ? Color.red : Color.secondary)
			}
			Spacer(minLength: 0)
		}
	}

	private var _headline: String {
		if _isBroken {
			return String.localized("Installation failed")
		}
		if _currentStage >= 4 {
			return String.localized("Finished. Check your Home Screen.")
		}
		return String.localized("Installing…")
	}

	@ViewBuilder
	private var _progressSection: some View {
		if _currentStage >= 3 && !_isBroken {
			VStack(alignment: .leading, spacing: 6) {
				ProgressView(value: viewModel.installProgress)
					.tint(NikaTheme.blue)
				Text("\(Int(viewModel.installProgress * 100))%")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	private var _checklistCard: some View {
		let steps = _checklist
		return VStack(spacing: 0) {
			ForEach(steps) { step in
				_row(step)
				if step.id != steps.last?.id {
					Divider().padding(.leading, 52)
				}
			}
		}
		.background(
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.fill(Color(uiColor: .secondarySystemGroupedBackground))
		)
	}

	private var _errorCard: some View {
		HStack(alignment: .top, spacing: 10) {
			Image(systemName: "exclamationmark.triangle.fill")
				.foregroundStyle(.red)
			Text(_failure?.localizedDescription ?? "")
				.font(.footnote)
				.frame(maxWidth: .infinity, alignment: .leading)
		}
		.padding(14)
		.background(
			RoundedRectangle(cornerRadius: 16, style: .continuous)
				.fill(Color.red.opacity(0.12))
		)
	}

	private var _actions: some View {
		VStack(spacing: 12) {
			if _usesDevice && !_hasPairing {
				Button {
					_showImporter = true
				} label: {
					Label(String.localized("Import pairing file"), systemImage: "doc.badge.plus")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.borderedProminent)
				.tint(NikaTheme.blue)
				.controlSize(.large)
			}

			if _isBroken, let retry = onRetry {
				Button {
					retry()
				} label: {
					Label(String.localized("Try again"), systemImage: "arrow.clockwise")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.bordered)
				.controlSize(.large)
			}

			if let share = onShare {
				Button {
					share()
				} label: {
					Label(String.localized("Share to SideStore or AltStore"), systemImage: "square.and.arrow.up")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.bordered)
				.controlSize(.large)
			}
		}
	}

	/// Copies the chosen file to the place the device connection reads, after checking it is a property list.
	private func _importPairing(_ result: Result<URL, Error>) {
		switch result {
		case .failure(let error):
			viewModel.status = .broken(InstallFailure.other(error.localizedDescription))
		case .success(let url):
			let accessed = url.startAccessingSecurityScopedResource()
			defer {
				if accessed {
					url.stopAccessingSecurityScopedResource()
				}
			}
			do {
				let data = try Data(contentsOf: url)
				_ = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
				try data.write(to: URL(fileURLWithPath: HeartbeatManager.pairingFile()), options: .atomic)
				_hasPairing = true
				onRetry?()
			} catch {
				viewModel.status = .broken(InstallFailure.other(String.localized("This file is not a valid pairing file.")))
			}
		}
	}

	private func _row(_ step: Step) -> some View {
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
