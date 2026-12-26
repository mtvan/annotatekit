// Where the launcher pill was dragged to, kept as shares of the room it has rather than as a point:
// 0 is the left or top end, 1 the right or bottom. A longer title then grows away from the nearest
// side, and a rotated or folded screen keeps the pill in the same part of it.
// Foundation only: the overlay supplies the sizes and saves the place between runs.

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public struct LauncherPlace: Equatable, Sendable {
    public let x: Double
    public let y: Double

    /// Shares outside 0…1 stop at the nearest end.
    public init(x: Double, y: Double) {
        self.x = min(max(x, 0), 1)
        self.y = min(max(y, 0), 1)
    }

    /// The place of a pill whose top-left corner is at `origin`; past the room's edge it stops there.
    /// Without any room to move in it's centered.
    public init(origin: CGPoint, in room: CGRect) {
        func share(_ value: CGFloat, from start: CGFloat, over length: CGFloat) -> Double {
            length > 0 ? Double((value - start) / length) : 0.5
        }
        self.init(x: share(origin.x, from: room.origin.x, over: room.size.width),
                  y: share(origin.y, from: room.origin.y, over: room.size.height))
    }

    /// The pill's top-left corner.
    public func origin(in room: CGRect) -> CGPoint {
        CGPoint(x: room.origin.x + room.size.width * CGFloat(x), y: room.origin.y + room.size.height * CGFloat(y))
    }

    /// Where the top-left corner of a `pill` can go on a screen: `gap` from its edges, and `top` from
    /// the top edge if that's more.
    public static func room(for pill: CGSize, on screen: CGRect, top: CGFloat, gap: CGFloat) -> CGRect {
        let top = max(top, gap)
        return CGRect(x: screen.origin.x + gap, y: screen.origin.y + top,
                      width: max(screen.size.width - gap * 2 - pill.width, 0),
                      height: max(screen.size.height - top - gap - pill.height, 0))
    }
}
