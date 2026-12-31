import AppKit
import Combine

/// Whether Settings or About is the key window, so File > Close can enable itself for them with no post open.
@MainActor
final class AuxiliaryWindowMonitor: ObservableObject {
    static let aboutIdentifier = NSUserInterfaceItemIdentifier("about")
    static let settingsIdentifier = NSUserInterfaceItemIdentifier("com_apple_SwiftUI_Settings_window")

    @Published private(set) var isFront = false
    private var observer: AnyCancellable?

    // Menus and panels post these too, and mid-change neither names the new key window, so read it afterwards.
    init(center: NotificationCenter = .default, keyWindow: @escaping () -> NSWindow? = { NSApp.keyWindow }) {
        observer = center.publisher(for: NSWindow.didBecomeKeyNotification)
            .merge(with: center.publisher(for: NSWindow.didResignKeyNotification))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                let isFront = Self.isAuxiliary(keyWindow())
                if self?.isFront != isFront { self?.isFront = isFront }
            }
    }

    static func isAuxiliary(_ window: NSWindow?) -> Bool {
        window?.identifier == settingsIdentifier || window?.identifier == aboutIdentifier
    }
}
