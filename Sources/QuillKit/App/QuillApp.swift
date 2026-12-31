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
    @StateObject private var auxiliaryWindow = AuxiliaryWindowMonitor()

    private static var aboutWindow: NSWindow?

    public init() {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    /// View → Show/Hide Post Settings, or Show/Hide Media Info in Media.
    private var panelMenuTitle: String {
        if appState.selectedSection == .media {
            return appState.isMediaInspectorOpen ? "Hide Media Info" : "Show Media Info"
        }
        return appState.postSettingsShowing ? "Hide Post Settings" : "Show Post Settings"
    }

    static func showAboutWindow() {
        if aboutWindow == nil {
            let hosting = NSHostingController(rootView: AboutView())
            let window = NSWindow(contentViewController: hosting)
            window.title = "About Quill"
            window.identifier = AuxiliaryWindowMonitor.aboutIdentifier
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.setContentSize(hosting.view.fittingSize)
            window.center()
            aboutWindow = window
        }
        aboutWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private static var frontAuxiliaryWindow: NSWindow? {
        AuxiliaryWindowMonitor.isAuxiliary(NSApp.keyWindow) ? NSApp.keyWindow : nil
    }

    private var closeMenuTitle: String {
        if auxiliaryWindow.isFront { return "Close Window" }
        return appState.selectedItem?.isPage == true ? "Close Page" : "Close Post"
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
                // The standard Mac set. Find Next/Previous open the bar when it is closed, as ⌘F does.
                Menu("Find") {
                    Button("Find…") {
                        appState.triggerFindBar = true
                    }
                    .keyboardShortcut("f", modifiers: .command)
                    Button("Find Next") {
                        appState.triggerFindNext = true
                    }
                    .keyboardShortcut("g", modifiers: .command)
                    Button("Find Previous") {
                        appState.triggerFindPrevious = true
                    }
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                }
                .disabled(!appState.editorIsMounted || !appState.editorContentReady || appState.editorInCodeView)
                // One submenu, not four Edit items: the menu is where the shortcuts are found, and the
                // way to move a block without dragging (VoiceOver, Full Keyboard Access).
                Menu("Move") {
                    Button("Block Up") {
                        appState.triggerMoveBlockUp = true
                    }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .control])
                    .disabled(!appState.editorIsMounted)
                    Button("Block Down") {
                        appState.triggerMoveBlockDown = true
                    }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .control])
                    .disabled(!appState.editorIsMounted)
                    Divider()
                    // A heading's whole section, from the Outline list (⌘ on the grip in the editor).
                    Button("Section Up") {
                        appState.triggerMoveSectionUp = true
                    }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .control, .shift])
                    .disabled(!appState.editorIsMounted || !appState.outlineSectionMoveUpEnabled)
                    Button("Section Down") {
                        appState.triggerMoveSectionDown = true
                    }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .control, .shift])
                    .disabled(!appState.editorIsMounted || !appState.outlineSectionMoveDownEnabled)
                }
                .disabled(!appState.editorIsMounted)
            }
            CommandGroup(replacing: .saveItem) {
                // Replacing .saveItem also removed the window's Close, so ⌘W is free. Clearing the
                // selection is what ⌘-clicking the sidebar row does: the editor's onDisappear
                // saves the post as switching to another item would.
                Button(closeMenuTitle) {
                    if let window = Self.frontAuxiliaryWindow {
                        window.performClose(nil)
                    } else {
                        appState.selectedItem = nil
                    }
                }
                .keyboardShortcut("w", modifiers: .command)
                .disabled(appState.selectedItem == nil && !auxiliaryWindow.isFront)

                Divider()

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
                Divider()
                // The sidebar's toggle is Quill's own button, and removing the system toggle also removed
                // the system's Show/Hide Sidebar item (Views/Sidebar/CLAUDE.md); this one replaces it.
                // Listed left to right as the window is: sidebar, the editor's code view, Outline, then the panel's own pane.
                Button(appState.sidebarVisibility == .detailOnly ? "Show Sidebar" : "Hide Sidebar") {
                    withAnimation {
                        appState.sidebarVisibility = appState.sidebarVisibility == .detailOnly ? .all : .detailOnly
                    }
                }
                .keyboardShortcut("s", modifiers: [.command, .control])
                .disabled(appState.credentials == nil)
                // The editor's own </> button: the post's HTML in place of the visual editor.
                Button(appState.editorInCodeView ? "Hide Code View" : "Show Code View") {
                    appState.triggerToggleCodeView = true
                }
                // A switch made while the post loads would be undone by its setContent.
                .disabled(!appState.editorIsMounted || !appState.editorContentReady)
                // Opens the pane with the list focused; pressed again in the list, it closes it.
                Button(appState.outlineToggleCloses ? "Hide Outline" : "Show Outline") {
                    appState.triggerToggleOutline = true
                }
                .keyboardShortcut("o", modifiers: [.command, .control])
                .disabled(!appState.editorIsMounted)
                // The toolbar's right-hand panel button: Post Settings on a post, Media Info in Media.
                // Like the button, it switches to settings from another pane rather than closing it.
                // One item whose title and action follow the section, not an if/else of two.
                Button(panelMenuTitle) {
                    if appState.selectedSection == .media {
                        withAnimation { appState.isMediaInspectorOpen.toggle() }
                    } else {
                        appState.triggerTogglePostSettings = true
                    }
                }
                .keyboardShortcut("i", modifiers: [.command, .option])
                .disabled(appState.selectedSection == .media
                          ? appState.selectedMedia == nil && !appState.isMediaInspectorOpen
                          : !appState.editorIsMounted)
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
