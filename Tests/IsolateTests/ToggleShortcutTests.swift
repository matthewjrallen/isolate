import AppKit
import Carbon.HIToolbox
import KeyboardShortcuts
import Testing
@testable import Isolate

@MainActor
@Suite(.serialized)
struct ToggleShortcutTests {
    private let hyper: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    private var testName: KeyboardShortcuts.Name { .init("isolate-test-\(UUID())") }

    @Test func noDefaultAndAssignmentSurvivesRegistrationRestart() {
        let name = testName
        let first = ToggleShortcut(name: name) {}
        let conventional = KeyboardShortcuts.Shortcut(.f17, modifiers: [.control, .option])
        let replacement = KeyboardShortcuts.Shortcut(.f17, modifiers: hyper)
        defer {
            first.stop()
            KeyboardShortcuts.setShortcut(nil, for: name)
        }

        first.start()
        #expect(first.configured == nil)
        #expect(first.registered == nil)
        first.assign(conventional)
        #expect(first.registered == conventional)
        first.assign(replacement)
        #expect(first.registered == replacement)
        #expect(KeyboardShortcuts.getShortcut(for: name) == replacement)

        first.stop()
        #expect(first.registered == nil)
        let relaunched = ToggleShortcut(name: name) {}
        relaunched.start()
        defer { relaunched.stop() }
        #expect(relaunched.registered == replacement)
        relaunched.assign(nil)
        #expect(relaunched.configured == nil)
        #expect(relaunched.registered == nil)
        #expect(KeyboardShortcuts.getShortcut(for: name) == nil)
    }

    @Test func keyEventsPreserveAllFourModifiers() throws {
        for key in [KeyboardShortcuts.Key.i, .space, .w] {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: hyper, timestamp: 0, windowNumber: 0,
                context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false,
                keyCode: UInt16(key.rawValue)
            ))
            let recorded = try #require(KeyboardShortcuts.Shortcut(event: event))
            #expect(recorded.key == key)
            #expect(recorded.modifiers == hyper)
            #expect(recorded.description.hasPrefix("⌃⌥⇧⌘"))
        }
    }

    @Test func nativeRecorderRecordsCancelsAndClears() throws {
        let app = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 60), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let original = KeyboardShortcuts.Shortcut(.f17, modifiers: [.control, .option])
        let hyperF17 = KeyboardShortcuts.Shortcut(.f17, modifiers: hyper)
        var changes: [KeyboardShortcuts.Shortcut?] = []
        let recorder = KeyboardShortcuts.RecorderCocoa(shortcut: original) { changes.append($0) }
        window.contentView?.addSubview(recorder)
        defer { window.close() }

        func press(_ key: KeyboardShortcuts.Key, modifiers: NSEvent.ModifierFlags = [], characters: String = "") throws {
            app.sendEvent(try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
                keyCode: UInt16(key.rawValue)
            )))
        }

        #expect(recorder.becomeFirstResponder())
        try press(.escape)
        #expect(recorder.shortcut == original)
        #expect(changes.isEmpty)

        #expect(recorder.becomeFirstResponder())
        try press(.f17, modifiers: hyper)
        #expect(recorder.shortcut == hyperF17)
        #expect(changes == [hyperF17])

        #expect(recorder.becomeFirstResponder())
        try press(.delete, characters: "\u{7f}")
        #expect(recorder.shortcut == nil)
        #expect(changes == [hyperF17, nil])
    }

    @Test func occupiedShortcutIsReportedAsInactiveAndCanBeReplaced() throws {
        let shortcut = KeyboardShortcuts.Shortcut(.f18, modifiers: hyper)
        var reservation: EventHotKeyRef?
        let result = RegisterEventHotKey(
            UInt32(shortcut.carbonKeyCode), UInt32(shortcut.carbonModifiers),
            EventHotKeyID(signature: 0x49534F54, id: 1), GetEventDispatcherTarget(),
            OptionBits(kEventHotKeyExclusive), &reservation
        )
        #expect(result == noErr)
        let registeredReservation = try #require(reservation)
        defer { UnregisterEventHotKey(registeredReservation) }

        let model = ToggleShortcut(name: testName) {}
        model.start()
        defer {
            model.assign(nil)
            model.stop()
        }
        model.assign(shortcut)
        #expect(model.configured == shortcut)
        #expect(model.registered == nil)

        let another = KeyboardShortcuts.Shortcut(.f19, modifiers: hyper)
        model.assign(another)
        #expect(model.registered == another)
        model.assign(.init(.comma, modifiers: .command))
        #expect(model.registered == nil)
    }

    @Test func deliberatePressesToggleTheExistingIsolationSessionOnce() {
        var session = IsolationSession<Int>()
        var restored: [Int] = []
        let model = ToggleShortcut(name: testName) {
            if session.isActive {
                session.restore {
                    restored.append($0)
                    return true
                }
            } else {
                session.activate([1, 2]) { _ in true }
            }
        }
        model.start()
        defer { model.stop() }

        model.handle(.keyUp)
        #expect(!session.isActive)
        model.handle(.keyDown)
        model.handle(.keyDown)
        #expect(!session.isActive)
        model.handle(.keyUp)
        model.handle(.keyUp)
        #expect(session.isActive)
        #expect(session.pendingCount == 2)

        model.handle(.keyDown)
        model.handle(.keyUp)
        #expect(!session.isActive)
        #expect(restored == [2, 1])
    }
}
