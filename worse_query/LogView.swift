import SwiftUI
import UIKit

struct LogView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject var console: Console
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        WTPageHeader(
                            kicker: "URZEXTWEAKS • LOG",
                            title: wtLang.tr("Log"),
                            subtitle: wtLang.tr("Live console output — newest lines at the bottom."),
                            friend: .cat
                        )

                        Text(console.output)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .wtGlassCard(cornerRadius: 16)
                            .id("log-bottom")
                            .wtScrollReveal()

                        Color.clear.frame(height: WTTabBarClearance.height(verticalSizeClass: verticalSizeClass, dynamicTypeSize: dynamicTypeSize, portrait: 32))
                    }
                    .padding(16)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle(wtLang.tr("Log"))
                // Always inline: the page carries its own header
                // block (kicker + big title).
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            shareLog()
                        } label: {
                            Label(wtLang.tr("Share Log"), systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.plain)
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(wtLang.tr("Clear")) {
                            console.output = ""
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onChange(of: console.output) { _, _ in
                    withAnimation(.wtMenu) {
                        proxy.scrollTo("log-bottom", anchor: .bottom)
                    }
                }
            }
        }
    }

    private func shareLog() {
        var lines = console.output.components(separatedBy: "\n")
        // Drop the empty tail left by a trailing newline; blank
        // lines inside the log are kept.
        if lines.last == "" { lines.removeLast() }
        let plist: [String: Any] = [
            "App": "URZEXTWEAKS",
            "ExportedAt": Date(),
            "LineCount": lines.count,
            "Lines": lines,
        ]
        guard let data = try? PropertyListSerialization.data(
            fromPropertyList: plist, format: .xml, options: 0
        ) else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkTweaks-Log.plist")
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return
        }
        presentLogShareSheet(url: url)
    }

    private func presentLogShareSheet(url: URL) {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes
                .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
                  let window = scene.windows.first(where: { $0.isKeyWindow }),
                  let presenter = topmostViewController(of: window.rootViewController)
            else { return }
            let activity = UIActivityViewController(
                activityItems: [url], applicationActivities: nil)
            if let popover = activity.popoverPresentationController {
                popover.sourceView = presenter.view
                popover.sourceRect = CGRect(
                    x: presenter.view.bounds.midX,
                    y: presenter.view.bounds.midY,
                    width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            presenter.present(activity, animated: true)
        }
    }

    private func topmostViewController(of root: UIViewController?) -> UIViewController? {
        var top = root
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
