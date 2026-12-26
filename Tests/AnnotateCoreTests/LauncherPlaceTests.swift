// The dragged launcher pill: it goes where it's dropped, stops at the edges and keeps to its side.

import Foundation
import Testing
@testable import AnnotateCore

struct LauncherPlaceTests {
    private let screen = CGRect(x: 0, y: 0, width: 400, height: 800)
    private let pill = CGSize(width: 100, height: 44)

    private func room(_ pill: CGSize, on screen: CGRect) -> CGRect {
        LauncherPlace.room(for: pill, on: screen, top: 60, gap: 8)
    }

    @Test func staysWhereItWasDropped() {
        let room = room(pill, on: screen), dropped = CGPoint(x: 120, y: 300)
        let origin = LauncherPlace(origin: dropped, in: room).origin(in: room)
        #expect(abs(origin.x - dropped.x) < 0.001)
        #expect(abs(origin.y - dropped.y) < 0.001)
    }

    @Test func stopsAtTheEdges() {
        let room = room(pill, on: screen)
        #expect(LauncherPlace(origin: CGPoint(x: -50, y: -50), in: room).origin(in: room) == CGPoint(x: 8, y: 60))
        #expect(LauncherPlace(origin: CGPoint(x: 900, y: 900), in: room).origin(in: room) == CGPoint(x: 292, y: 748))
    }

    @Test func aLongerTitleKeepsToItsSide() {
        let right = LauncherPlace(x: 1, y: 0.5), wide = CGSize(width: 220, height: 44)
        #expect(right.origin(in: room(pill, on: screen)).x + pill.width == 392)
        #expect(right.origin(in: room(wide, on: screen)).x + wide.width == 392)
        #expect(LauncherPlace(x: 0, y: 0.5).origin(in: room(wide, on: screen)).x == 8)
    }

    @Test func staysOnScreenWhenItTurns() {
        let turned = CGRect(x: 0, y: 0, width: 800, height: 400), room = room(pill, on: turned)
        let origin = LauncherPlace(x: 1, y: 1).origin(in: room)
        #expect(origin == CGPoint(x: 692, y: 348))
    }

    @Test func aScreenWithNoRoomCentersIt() {
        let tiny = room(CGSize(width: 500, height: 44), on: screen)
        #expect(tiny.size.width == 0)
        #expect(LauncherPlace(origin: .zero, in: tiny).x == 0.5)
    }

    @Test func sharesStayInRange() {
        #expect(LauncherPlace(x: -1, y: 2) == LauncherPlace(x: 0, y: 1))
    }
}
