import AppKit
import Testing
@testable import QuillKit

@MainActor
@Suite struct AuxiliaryWindowMonitorTests {
    private let center = NotificationCenter()

    private func window(_ identifier: NSUserInterfaceItemIdentifier?) -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.identifier = identifier
        return window
    }

    private func mainQueueDrained() async {
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
    }

    @Test func isFrontOnlyWhileSettingsOrAboutIsKey() async {
        var key: NSWindow?
        let monitor = AuxiliaryWindowMonitor(center: center, keyWindow: { key })
        #expect(!monitor.isFront)
        for identifier in [AuxiliaryWindowMonitor.settingsIdentifier, AuxiliaryWindowMonitor.aboutIdentifier] {
            let auxiliary = window(identifier)
            key = auxiliary
            center.post(name: NSWindow.didBecomeKeyNotification, object: auxiliary)
            await mainQueueDrained()
            #expect(monitor.isFront)
            key = window(.init("main-AppWindow-1"))
            center.post(name: NSWindow.didResignKeyNotification, object: auxiliary)
            await mainQueueDrained()
            #expect(!monitor.isFront)
        }
    }

    @Test func aMenuOpeningAndClosingLeavesSettingsInFront() async {
        let settings = window(AuxiliaryWindowMonitor.settingsIdentifier), menu = window(nil)
        let monitor = AuxiliaryWindowMonitor(center: center, keyWindow: { settings })
        center.post(name: NSWindow.didBecomeKeyNotification, object: menu)
        center.post(name: NSWindow.didResignKeyNotification, object: menu)
        await mainQueueDrained()
        #expect(monitor.isFront)
    }
}
