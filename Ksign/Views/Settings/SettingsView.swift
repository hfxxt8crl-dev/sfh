//
//  SettingsView.swift
//  NIKASIGN
//

import SwiftUI
import NimbleViews

// MARK: - View
struct SettingsView: View {
    @AppStorage("feather.selectedCert") private var _storedSelectedCert: Int = 0
    @FetchRequest(
        entity: CertificatePair.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \CertificatePair.date, ascending: false)],
        animation: .snappy
    ) private var _certificates: FetchedResults<CertificatePair>

    private var selectedCertificate: CertificatePair? {
        guard
            _storedSelectedCert >= 0,
            _storedSelectedCert < _certificates.count
        else {
            return nil
        }
        return _certificates[_storedSelectedCert]
    }

    private let _telegramUrl = "https://t.me/Sanji1-Owner"

    // MARK: Body
    var body: some View {
        NBNavigationView(.localized("Settings")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    _heroCard

                    VStack(alignment: .leading, spacing: 12) {
                        _sectionHeader(.localized("Features"))
                        _tilesGrid
                    }

                    _communityCard

                    VStack(alignment: .leading, spacing: 12) {
                        _certificateCard
                        _footer(.localized("Add and manage certificates used for signing applications."))
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        _sectionHeader(.localized("Misc"))
                        _filesCard
                        _footer(.localized("All of NIKA SIGN files except certificates are contained in the documents directory, here are some quick links to these."))
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        _resetCard
                        _footer(.localized("Reset the applications sources, certificates, apps, and general contents."))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 40)
                .frame(maxWidth: 640)
            }
            .background(_background)
        }
    }
}

// MARK: - View extension
extension SettingsView {

    // MARK: Hero

    /// Brand header: glowing logo, name, tagline and the app version.
    private var _heroCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [NikaTheme.blue.opacity(0.55), Color.clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: 110
                        )
                    )
                    .frame(width: 220, height: 220)

                Image("NikaLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 104, height: 104)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .shadow(color: NikaTheme.cyan.opacity(0.45), radius: 18)
            }

            VStack(spacing: 6) {
                Text("NIKA SIGN")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundColor(NikaTheme.silver)
                Text(NikaTheme.tagline)
                    .font(.caption.weight(.bold))
                    .foregroundColor(NikaTheme.cyan)
            }

            Text(_versionText)
                .font(.footnote.weight(.semibold))
                .foregroundColor(NikaTheme.silver)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(0.08)))
                .overlay(Capsule().stroke(NikaTheme.cyan.opacity(0.5), lineWidth: 1))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(NikaTheme.heroFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(NikaTheme.blue.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: NikaTheme.blue.opacity(0.25), radius: 24, y: 10)
    }

    private var _versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "Version \(version)"
    }

    // MARK: Quick access tiles

    private var _tilesGrid: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                _tile(.localized("Signing Options"), icon: "gearshape.2.fill", colors: [.purple, .indigo]) {
                    ConfigurationView()
                }
                _tile(.localized("Installation"), icon: "server.rack", colors: [.teal, .cyan]) {
                    InstallationView()
                }
            }
            HStack(spacing: 12) {
                _tile(.localized("Archive & Extraction"), icon: "archivebox.fill", colors: [.orange, .yellow]) {
                    ArchiveView()
                }
                _tile(.localized("App Features"), icon: "sparkles", colors: [.pink, .red]) {
                    AppFeaturesView()
                }
            }
            HStack(spacing: 12) {
                _tile(.localized("Appearance"), icon: "paintbrush.fill", colors: [.blue, .indigo]) {
                    AppearanceView()
                }
                _tile(.localized("Logs"), icon: "apple.terminal", colors: [.green, .mint]) {
                    LogsView(manager: LogsManager.shared)
                }
            }
        }
    }

    private func _tile<Destination: View>(
        _ title: String,
        icon: String,
        colors: [Color],
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        let accent = colors.first ?? NikaTheme.blue
        return NavigationLink(destination: destination()) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    )
                    .shadow(color: accent.opacity(0.35), radius: 8, y: 4)

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(accent.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(TilePressStyle())
    }

    // MARK: Community

    private var _communityCard: some View {
        _card {
            NavigationLink(destination: AboutNyaView()) {
                _row(
                    icon: "info.circle.fill",
                    colors: [NikaTheme.blue, NikaTheme.cyan],
                    title: .localized("About"),
                    trailing: "chevron.right"
                )
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 66)

            Button {
                UIApplication.open(_telegramUrl)
            } label: {
                _row(
                    icon: "paperplane.fill",
                    colors: [Color(red: 0.16, green: 0.62, blue: 0.95), Color(red: 0.36, green: 0.80, blue: 1.0)],
                    title: .localized("Telegram Channel"),
                    trailing: "arrow.up.right"
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Certificates

    private var _certificateCard: some View {
        _card {
            if let cert = selectedCertificate {
                CertificatesCellView(cert: cert)
                    .padding(16)
            } else {
                Text(.localized("No Certificate"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(16)
            }

            Divider().padding(.leading, 16)

            NavigationLink(destination: CertificatesView()) {
                _row(
                    icon: "signature",
                    colors: [NikaTheme.blue, NikaTheme.cyan],
                    title: .localized("Certificates"),
                    trailing: "chevron.right"
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Files

    private var _filesCard: some View {
        _card {
            Button {
                UIApplication.open(URL.documentsDirectory.toSharedDocumentsURL()!)
            } label: {
                _row(
                    icon: "folder.fill",
                    colors: [.orange, .yellow],
                    title: .localized("Open Documents"),
                    trailing: "arrow.up.right"
                )
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 66)

            Button {
                UIApplication.open(FileManager.default.archives.toSharedDocumentsURL()!)
            } label: {
                _row(
                    icon: "archivebox.fill",
                    colors: [.orange, .yellow],
                    title: .localized("Open Archives"),
                    trailing: "arrow.up.right"
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Reset

    private var _resetCard: some View {
        _card {
            NavigationLink(destination: ResetView()) {
                _row(
                    icon: "trash.fill",
                    colors: [.red, .pink],
                    title: .localized("Reset"),
                    trailing: "chevron.right"
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Building blocks

    private var _background: some View {
        ZStack(alignment: .top) {
            Color(uiColor: .systemGroupedBackground)
            Rectangle()
                .fill(
                    RadialGradient(
                        colors: [NikaTheme.blue.opacity(0.28), Color.clear],
                        center: .top,
                        startRadius: 0,
                        endRadius: 420
                    )
                )
                .frame(height: 460)
        }
        .ignoresSafeArea()
    }

    private func _card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func _row(icon: String, colors: [Color], title: String, trailing: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                )

            Text(title)
                .font(.body)
                .foregroundColor(.primary)

            Spacer(minLength: 0)

            Image(systemName: trailing)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func _sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .foregroundColor(.primary)
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func _footer(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundColor(.secondary)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Button style
fileprivate struct TilePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.75), value: configuration.isPressed)
    }
}
