import SwiftUI

final class QuillAppDelegate: NSObject, NSApplicationDelegate {
    weak var appState: AppState?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let persist = appState?.persistOpenPost?.run else { return .terminateNow }
        Task { @MainActor in
            await persist()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

public struct QuillApp: App {
    @NSApplicationDelegateAdaptor(QuillAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()
    @StateObject private var appServices = AppServices()

    private static var aboutWindow: NSWindow?

    public init() {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    static func showAboutWindow() {
        if aboutWindow == nil {
            let hosting = NSHostingController(rootView: AboutView())
            let window = NSWindow(contentViewController: hosting)
            window.title = "About Quill"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.setContentSize(hosting.view.fittingSize)
            window.center()
            aboutWindow = window
        }
        aboutWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public var body: some Scene {
        WindowGroup("Quill", id: "main") {
            ContentView()
                .environmentObject(appState)
                .environmentObject(appServices)
                .onAppear { appDelegate.appState = appState }
                .alert("Local Storage Unavailable", isPresented: $appServices.storageUnavailable) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Quill couldn't open its local database, so drafts and autosaves won't be saved and will be lost when you quit. Check available disk space and the permissions on your Application Support folder.")
                }
        }
        .handlesExternalEvents(matching: ["*"])
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Quill") {
                    QuillApp.showAboutWindow()
                }
            }
            CommandGroup(after: .pasteboard) {
                Button("Paste as Markdown") {
                    appState.triggerPasteMarkdown = true
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])
                .disabled(!appState.editorIsMounted)
                Button("Find…") {
                    appState.triggerFindBar = true
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(!appState.editorIsMounted)
                Button("Move Block Up") {
                    appState.triggerMoveBlockUp = true
                }
                .keyboardShortcut(.upArrow, modifiers: [.command, .control])
                .disabled(!appState.editorIsMounted)
                Button("Move Block Down") {
                    appState.triggerMoveBlockDown = true
                }
                .keyboardShortcut(.downArrow, modifiers: [.command, .control])
                .disabled(!appState.editorIsMounted)
                // A heading's whole section, from the Outline list (⌘ on the grip in the editor).
                Button("Move Section Up") {
                    appState.triggerMoveSectionUp = true
                }
                .keyboardShortcut(.upArrow, modifiers: [.command, .control, .shift])
                .disabled(!appState.editorIsMounted || !appState.outlineSectionMoveUpEnabled)
                Button("Move Section Down") {
                    appState.triggerMoveSectionDown = true
                }
                .keyboardShortcut(.downArrow, modifiers: [.command, .control, .shift])
                .disabled(!appState.editorIsMounted || !appState.outlineSectionMoveDownEnabled)
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save") {
                    appState.triggerSave = true
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(appState.selectedItem == nil || appState.editorIsSaving)

                Button(appState.editorPublishTitle) {
                    appState.triggerPublish = true
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(appState.selectedItem == nil || appState.editorIsSaving)

                Divider()

                Button("Revert to Saved") {
                    appState.triggerRevert = true
                }
                .disabled(!appState.editorIsDirty || appState.selectedItem?.isRemote != true)

                Button(appState.editorPreviewShowsEdits ? "Preview in Browser" : "View in Browser") {
                    appState.triggerPreview = true
                }
                .disabled(appState.selectedItem?.isRemote != true || appState.editorIsSaving)
            }
            CommandGroup(after: .toolbar) {
                Button("Refresh") {
                    appState.triggerRefresh = true
                }
                .keyboardShortcut("r", modifiers: .command)
                // Opens the pane with the list focused; pressed again in the list, it closes it.
                Button(appState.outlineToggleCloses ? "Hide Outline" : "Show Outline") {
                    appState.triggerToggleOutline = true
                }
                .keyboardShortcut("o", modifiers: [.command, .control])
                .disabled(!appState.editorIsMounted)
            }
            CommandGroup(replacing: .help) {
                Button("User Guide") {
                    NSWorkspace.shared.open(URL(string: "https://quill.siolon.com/docs.html")!)
                }
                Button("Changelog") {
                    NSWorkspace.shared.open(URL(string: "https://quill.siolon.com/changelog.html")!)
                }
            }
            CommandGroup(replacing: .newItem) {
                Button("New Post") {
                    appState.createNewDraft(type: "post", draftStore: appServices.draftStore)
                }
                .keyboardShortcut("n", modifiers: .command)
                Button("New Page") {
                    appState.createNewDraft(type: "page", draftStore: appServices.draftStore)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                Divider()
                Button("New Media\u{2026}") {
                    appState.switchSection(to: .media) { appState.triggerMediaUpload = true }
                }
                .keyboardShortcut("n", modifiers: [.command, .option])
            }
        }

        Settings {
            PreferencesView(posts: appState.posts, credentials: appState.credentials, onSave: { creds in
                Task { await appState.connect(creds) }
            }, onSaveAISettings: { settings in
                appState.aiSettings = settings
            })
        }
    }
}
