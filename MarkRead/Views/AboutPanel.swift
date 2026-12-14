import AppKit
import SwiftUI

/// 「关于指月 / About MarkRead」窗口
/// 版式参照海印 AboutPanel：图标 64pt → 名字 → 版本 → 40pt 细线 → 经文（仅中文，楷体）→ 含义 → 底部定位与家族行（仅中文）。
enum AboutPanel {
    private static var window: NSWindow?
    private static var hostingController: NSHostingController<AboutView>?

    /// 显示关于窗口；languageOverride 与 appearanceOverride 仅用于命令行预览，不影响用户偏好设置
    static func show(
        languageOverride: AppLanguage? = nil,
        appearanceOverride: ColorScheme? = nil
    ) {
        NSApp.activate(ignoringOtherApps: true)

        let root = AboutView(
            languageOverride: languageOverride,
            appearanceOverride: appearanceOverride,
            onLayoutChanged: {
                if let w = window {
                    applyWindowStyle(w, languageOverride: languageOverride, appearanceOverride: appearanceOverride)
                }
                resizeToFit()
            }
        )

        if let existingWindow = window, let host = hostingController {
            host.rootView = root
            applyWindowStyle(existingWindow, languageOverride: languageOverride, appearanceOverride: appearanceOverride)
            resizeToFit()
            existingWindow.makeKeyAndOrderFront(nil)
            return
        }

        let host = NSHostingController(rootView: root)
        let panelWindow = NSWindow(contentViewController: host)
        panelWindow.styleMask = [.titled, .closable, .fullSizeContentView]
        panelWindow.titlebarAppearsTransparent = true
        panelWindow.titleVisibility = .hidden
        panelWindow.isMovableByWindowBackground = true
        panelWindow.isReleasedWhenClosed = false
        applyWindowStyle(panelWindow, languageOverride: languageOverride, appearanceOverride: appearanceOverride)
        panelWindow.setContentSize(host.view.fittingSize)
        panelWindow.center()

        hostingController = host
        window = panelWindow
        panelWindow.makeKeyAndOrderFront(nil)
    }

    private static func applyWindowStyle(
        _ target: NSWindow,
        languageOverride: AppLanguage?,
        appearanceOverride: ColorScheme?
    ) {
        let l10n = L10n(languageOverride ?? ReaderPreferences.shared.language)
        target.title = l10n.aboutMenu

        let scheme = appearanceOverride ?? ReaderPreferences.shared.theme.preferredColorScheme
        switch scheme {
        case .dark:
            target.appearance = NSAppearance(named: .darkAqua)
        case .light:
            target.appearance = NSAppearance(named: .aqua)
        case nil:
            target.appearance = nil
        @unknown default:
            target.appearance = nil
        }
    }

    private static func resizeToFit() {
        guard let window, let host = hostingController else { return }
        DispatchQueue.main.async {
            let size = host.view.fittingSize
            guard size.width > 0, size.height > 0 else { return }
            window.setContentSize(size)
        }
    }
}

private struct AboutView: View {
    let languageOverride: AppLanguage?
    let appearanceOverride: ColorScheme?
    let onLayoutChanged: () -> Void

    @ObservedObject private var preferences = ReaderPreferences.shared
    @Environment(\.colorScheme) private var colorScheme

    private var effectiveLanguage: AppLanguage {
        languageOverride ?? preferences.language
    }

    private var effectiveColorScheme: ColorScheme? {
        appearanceOverride ?? preferences.theme.preferredColorScheme
    }

    private var l10n: L10n {
        L10n(effectiveLanguage)
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? ""
        return l10n.aboutVersion(short: short, build: build)
    }

    /// 与海印 DS.canvas 一致的浅色 / 暗夜背景色
    private var canvasColor: Color {
        let isDark = (effectiveColorScheme ?? colorScheme) == .dark
        return isDark
            ? Color(red: 22.0 / 255.0, green: 22.0 / 255.0, blue: 25.0 / 255.0)
            : Color(red: 246.0 / 255.0, green: 246.0 / 255.0, blue: 248.0 / 255.0)
    }

    /// 楷体：本机有「Kaiti SC」就用，没有时 SwiftUI 自动退回系统字体
    private func kai(_ size: CGFloat) -> Font {
        .custom("Kaiti SC", size: size)
    }

    /// 优先直接读取当前包内 AppIcon.icns，避免升级后被系统 IconServices 旧图标缓存干扰
    private var appIconImage: NSImage {
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let image = NSImage(contentsOf: icnsURL) {
            return image
        }
        return NSApp.applicationIconImage
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: appIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 64, height: 64)
                .padding(.top, 30)

            if l10n.isChinese {
                Text(l10n.appDisplayName)
                    .font(kai(28))
                    .foregroundStyle(.primary)
                    .padding(.top, 6)
            } else {
                Text(l10n.appDisplayName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.primary)
                    .padding(.top, 8)
            }

            Text(versionText)
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)

            Rectangle()
                .fill(Color.secondary.opacity(0.18))
                .frame(width: 40, height: 1)
                .padding(.top, 16)

            if !l10n.aboutScriptureLines.isEmpty {
                VStack(spacing: 6) {
                    ForEach(l10n.aboutScriptureLines, id: \.self) { line in
                        Text(line)
                    }
                }
                .font(kai(20))
                .foregroundStyle(.primary)
                .padding(.top, 16)
            }

            VStack(spacing: 6) {
                ForEach(l10n.aboutMeaningLines, id: \.self) { line in
                    Text(line)
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 16)
            .padding(.horizontal, 20)

            Text(l10n.aboutTagline)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .padding(.top, 18)
                .padding(.bottom, l10n.aboutFamilyLine == nil ? 22 : 0)

            if let familyLine = l10n.aboutFamilyLine {
                Text(familyLine)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
            }
        }
        .frame(width: 360)
        .background(canvasColor)
        .preferredColorScheme(effectiveColorScheme)
        .onChange(of: preferences.language) { _ in
            onLayoutChanged()
        }
        .onChange(of: preferences.theme) { _ in
            onLayoutChanged()
        }
    }
}
