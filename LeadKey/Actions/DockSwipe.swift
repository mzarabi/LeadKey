import CoreGraphics
import Foundation

// MIT License
//
// Copyright (c) 2026 jurplel
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

/// A synthetic trackpad swipe between Spaces. Almost no travel and a very high velocity, so the
/// Dock switches without animating. macOS 27 needs a different event format from macOS 26.
///
/// The technique and event layout are ported from InstantSpaceSwitcher
/// (https://github.com/jurplel/InstantSpaceSwitcher), under the license above.
nonisolated enum DockSwipe {
    enum Phase: Int64, CaseIterable { case began = 1, changed = 2, ended = 4 }

    private static func field(_ raw: UInt32) -> CGEventField { unsafeBitCast(raw, to: CGEventField.self) }
    private static let eventType = field(55), hidType = field(110), motion = field(123), progress = field(124)
    private static let positionX = field(125), velocityX = field(129), velocityY = field(130)
    private static let phase = field(132), phaseAlias = field(134), zoomDeltaY = field(138), timeAlias = field(169)
    private static let gestureEvent: Int64 = 29, dockControlEvent: Int64 = 30, dockSwipe: Int64 = 23

    /// Moves one Space left or right. The caller must make sure there is a Space in that
    /// direction: swiping past the last one can hang the Dock. False if the events can't be built.
    static func step(right: Bool) -> Bool {
        let modern = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
        var events: [CGEvent] = []
        for p in Phase.allCases {
            guard let made = modern ? modernEvents(p, right: right) : legacyEvents(p, right: right) else { return false }
            events += made
        }
        events.forEach { $0.post(tap: .cgSessionEventTap) }
        return true
    }

    private static func base(_ p: Phase) -> CGEvent? {
        guard let event = CGEvent(source: nil) else { return nil }
        event.setIntegerValueField(eventType, value: dockControlEvent)
        event.setIntegerValueField(hidType, value: dockSwipe)
        event.setIntegerValueField(phase, value: p.rawValue)
        event.setIntegerValueField(motion, value: 1)
        return event
    }

    private static func legacyEvents(_ p: Phase, right: Bool) -> [CGEvent]? {
        guard let event = base(p) else { return nil }
        let sign: Double = right ? 1 : -1
        event.setDoubleValueField(progress, value: sign * 0.000016)
        event.setDoubleValueField(velocityX, value: sign * 2000)
        event.setDoubleValueField(velocityY, value: sign * 2000)
        return [event]
    }

    private static func modernEvents(_ p: Phase, right: Bool) -> [CGEvent]? {
        guard let event = base(p), let companion = CGEvent(source: nil) else { return nil }
        let natural = UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
        let sign: Double = (right ? -1 : 1) * (natural ? 1 : -1)
        event.setDoubleValueField(progress, value: sign * 0.000016)
        event.setIntegerValueField(phaseAlias, value: p.rawValue)
        event.setDoubleValueField(zoomDeltaY, value: 3)
        event.setDoubleValueField(timeAlias, value: Double(mach_absolute_time()))
        event.setDoubleValueField(positionX, value: 0.1)
        if p == .ended { event.setDoubleValueField(velocityX, value: sign * 9999) }
        guard let augmented = addingHIDPayload(to: event) else { return nil }
        companion.setIntegerValueField(eventType, value: gestureEvent)
        return [augmented, companion]
    }

    /// macOS 27's Dock reads the swipe from an IOHID payload, which `CGEvent` has no setter for,
    /// so it is appended to the serialized event as field 4205.
    private static func addingHIDPayload(to event: CGEvent) -> CGEvent? {
        guard let serialized = event.data as Data?, serialized.starts(with: [0, 0, 0, 2]) else { return nil }
        let p = event.getIntegerValueField(phase)
        let vx = event.getDoubleValueField(velocityX), vy = event.getDoubleValueField(velocityY)
        let withVelocity = vx != 0 || vy != 0 || p == Phase.ended.rawValue

        var payload = Data()
        func put<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { payload.append(contentsOf: $0) }
        }
        func fixed(_ value: Double) -> Int32 {
            let result = Int32(value * 65536)
            return result == 0 && value != 0 ? (value > 0 ? 1 : -1) : result
        }
        // Queue element header: timestamp, sender, options, attribute length, event count.
        put(event.timestamp == 0 ? mach_absolute_time() : event.timestamp)
        put(UInt64(0)); put(UInt32(0)); put(UInt32(0)); put(UInt32(withVelocity ? 2 : 1))
        // Fluid touch gesture: size, type, options, depth + padding, then position, mask, motion, flavor, progress.
        put(UInt32(40)); put(UInt32(23)); put(UInt32(p & 0xFF) << 24); put(UInt32(0))
        put(fixed(event.getDoubleValueField(positionX))); put(fixed(event.getDoubleValueField(field(126)))); put(Int32(0))
        put(UInt32(truncatingIfNeeded: event.getIntegerValueField(field(115))))
        put(UInt16(truncatingIfNeeded: event.getIntegerValueField(motion))); put(UInt16(3))
        put(fixed(event.getDoubleValueField(progress)))
        if withVelocity {
            // Velocity child event: size, type, options, depth 1 + padding, x, y, z.
            put(UInt32(28)); put(UInt32(9)); put(UInt32(0)); put(UInt32(1))
            put(fixed(vx)); put(fixed(vy)); put(Int32(0))
        }

        var data = serialized
        data.append(contentsOf: [UInt8(payload.count >> 8), UInt8(payload.count & 0xFF), UInt8(4205 >> 8), UInt8(4205 & 0xFF)])
        data.append(payload)
        return CGEvent(withDataAllocator: nil, data: data as CFData)
    }
}
