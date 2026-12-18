import AppKit
import ApplicationServices

@MainActor
enum InstantSpace {
    private static var inFlight: Task<Void, Never>?

    static func jump(
        toWindowOf pid: pid_t,
        activate: @MainActor () -> Void,
        completion: @escaping @MainActor () -> Void
    ) -> Bool {
        guard AXIsProcessTrusted(), inFlight == nil else { return false }
        let spaces = SkyLight.windows(of: pid).map { SkyLight.spaces(of: $0) }.filter { !$0.isEmpty }
        guard spaces.allSatisfy({ $0.isDisjoint(with: SkyLight.visibleSpaces()) }),
              let destination = spaces.first(where: { $0.count == 1 })?.first,
              let active = SkyLight.activeSpace() else { return false }
        let displays = SkyLight.displaySpaces()
        guard let steps = SpaceSteps.steps(active: active, target: destination, displays: displays),
              pointerIsOnDisplay(holding: active, displays: displays) else { return false }

        activate()
        inFlight = Task {
            await move(by: steps)
            inFlight = nil
            completion()
        }
        return true
    }

    private static func move(by steps: Int) async {
        for _ in 0..<abs(steps) {
            guard let from = SkyLight.activeSpace(), DockSwipe.step(right: steps > 0) else { return }
            let deadline = ContinuousClock.now + .milliseconds(500)
            while SkyLight.activeSpace() == from {
                guard ContinuousClock.now < deadline,
                      (try? await Task.sleep(for: .milliseconds(10))) != nil else { return }
            }
        }
    }

    private static func pointerIsOnDisplay(holding active: UInt64, displays: [DisplaySpaces]) -> Bool {
        guard displays.count > 1 else { return true }
        guard let point = CGEvent(source: nil)?.location else { return false }
        var display: CGDirectDisplayID = 0
        var count: UInt32 = 0
        guard CGGetDisplaysWithPoint(point, 1, &display, &count) == .success, count > 0,
              let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
              let identifier = CFUUIDCreateString(nil, uuid) as String? else { return false }
        return displays.first { $0.identifier == identifier }?.spaces.contains(active) ?? false
    }
}

private enum SkyLight {
    private typealias MainConnectionFn = @convention(c) () -> Int32
    private typealias DisplaySpacesFn = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private typealias SpacesForWindowsFn = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
    private typealias ActiveSpaceFn = @convention(c) (Int32) -> UInt64

    private static let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        _ = library
        guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }

    private static let mainConnection = symbol("CGSMainConnectionID", as: MainConnectionFn.self)
    private static let copyDisplaySpaces = symbol("CGSCopyManagedDisplaySpaces", as: DisplaySpacesFn.self)
    private static let spacesForWindows = symbol("CGSCopySpacesForWindows", as: SpacesForWindowsFn.self)
    private static let getActiveSpace = symbol("CGSGetActiveSpace", as: ActiveSpaceFn.self)

    static func activeSpace() -> UInt64? {
        guard let mainConnection, let getActiveSpace else { return nil }
        let space = getActiveSpace(mainConnection())
        return space == 0 ? nil : space
    }

    static func displaySpaces() -> [DisplaySpaces] {
        managedDisplays().map { display in
            DisplaySpaces(
                identifier: display["Display Identifier"] as? String ?? "",
                spaces: (display["Spaces"] as? [[String: Any]] ?? []).compactMap { $0["id64"] as? UInt64 })
        }
    }

    static func visibleSpaces() -> Set<UInt64> {
        Set(managedDisplays().compactMap { ($0["Current Space"] as? [String: Any])?["id64"] as? UInt64 })
    }

    static func spaces(of window: CGWindowID) -> Set<UInt64> {
        guard let mainConnection, let spacesForWindows,
              let found = spacesForWindows(mainConnection(), 7, [NSNumber(value: window)] as CFArray)?
                  .takeRetainedValue() as? [NSNumber] else { return [] }
        return Set(found.map(\.uint64Value))
    }

    static func windows(of pid: pid_t) -> [CGWindowID] {
        windowList().compactMap { info in
            guard info[kCGWindowOwnerPID as String] as? pid_t == pid,
                  info[kCGWindowLayer as String] as? Int == 0,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let bounds = (info[kCGWindowBounds as String] as? NSDictionary).flatMap({ CGRect(dictionaryRepresentation: $0) }),
                  bounds.width >= 100, bounds.height >= 100 else { return nil }
            return id
        }
    }

    private static func windowList() -> [[String: Any]] {
        CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    }

    private static func managedDisplays() -> [[String: Any]] {
        guard let mainConnection, let copyDisplaySpaces else { return [] }
        return copyDisplaySpaces(mainConnection())?.takeRetainedValue() as? [[String: Any]] ?? []
    }
}
