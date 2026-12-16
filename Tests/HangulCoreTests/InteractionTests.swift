import Foundation
import CoreGraphics
import Testing
@testable import HangulCore

@Test func dwellDoesNotPollOrTurnMotionIntoCredits() {
    var gate = Dwell()
    for n in 0..<500 {
        let time = Double(n) / 1000
        gate.move(to: CGPoint(x: n, y: 30), now: time)
        let emitted = gate.take(now: time)
        #expect(emitted == nil)
    }
    let stop = gate.take(now: 0.7)
    #expect(stop == CGPoint(x: 499, y: 30))
    for n in 1..<100 {
        gate.move(to: CGPoint(x: 498, y: 30), now: Double(n))
        let again = gate.take(now: Double(n) + 0.5)
        #expect(again == nil)
    }
    gate.move(to: CGPoint(x: 522, y: 30), now: 101)
    let next = gate.take(now: 101.2)
    #expect(next == CGPoint(x: 522, y: 30))
}

@Test func conversionUsesPrimaryOriginWithMultipleMonitors() {
    let above = CGRect(x: -1340, y: -890, width: 112, height: 30)
    let below = CGRect(x: 500, y: 1520, width: 12, height: 18)
    let right = CGRect(x: 2395, y: 480, width: 67, height: 44)
    for rect in [above, below, right] {
        let flipped = Geometry.flip(rect, primaryTop: 1080)
        #expect(Geometry.flip(flipped, primaryTop: 1080) == rect)
    }
    #expect(Geometry.flip(above, primaryTop: 1080).minY == 1940)
    #expect(Geometry.flip(below, primaryTop: 1080).maxY == -440)
}

@Test func chipsFitEveryEdgeAvoidCollisionsAndDoNotCoverControls() throws {
    let badge = CGSize(width: 115, height: 30)
    for screen in [CGRect(x: -1600, y: 0, width: 1600, height: 900),
                   CGRect(x: 0, y: 0, width: 1440, height: 900),
                   CGRect(x: 180, y: 900, width: 1200, height: 800)] {
        for x in [screen.minX, screen.midX, screen.maxX - 210] {
            for y in [screen.minY, screen.midY, screen.maxY - 24] {
                let control = CGRect(x: x, y: y, width: 210, height: 24)
                let one = try #require(Geometry.adjacent(to: control, size: badge, screen: screen, menu: true, avoiding: []))
                let two = try #require(Geometry.adjacent(to: control, size: badge, screen: screen, menu: false, avoiding: [one]))
                #expect(screen.contains(one) && screen.contains(two))
                #expect(!control.intersects(one) && !control.intersects(two))
                #expect(!one.intersects(two))
            }
        }
    }
    let tiny = CGRect(x: 0, y: 0, width: 60, height: 40)
    #expect(Geometry.adjacent(to: tiny, size: badge, screen: tiny, menu: true, avoiding: []) == nil)
}

@Test func titlesCoverOnlyMenuTextWhenThereIsRoom() throws {
    let wide = CGRect(x: 0, y: 0, width: 240, height: 24)
    let tiny = CGRect(x: 0, y: 0, width: 92, height: 24)
    func target(_ role: Role, title: String? = "Open") throws -> Target {
        try #require(Target(role: role, attributes: Attributes(title: title, description: "Open", frame: wide, enabled: true)))
    }
    let item = try target(.menuItem)
    let area = try #require(Geometry.labelRegion(for: item, box: wide, source: 36, translation: 29))
    #expect(area.minX >= 16 && area.maxX <= wide.maxX - 52)
    #expect(Geometry.labelRegion(for: item, box: tiny, source: 36, translation: 29) == nil)
    for other in try [target(.button), target(.checkbox), target(.menuItem, title: nil)] {
        #expect(Geometry.labelRegion(for: other, box: wide, source: 36, translation: 29) == nil)
    }
    let header = try target(.menuBarItem)
    #expect(Geometry.labelRegion(for: header, box: tiny, source: 66, translation: 31) != nil)
    #expect(Geometry.labelRegion(for: header, box: tiny, source: 66, translation: 120) == nil)
}

@Test func fourLabelsFitWithoutMaskingEachOtherOrOtherControls() throws {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let size = CGSize(width: 140, height: 30)
    for menu in [true, false] {
        let controls = (0..<4).map { n in
            menu ? CGRect(x: 550, y: 540 + 24 * n, width: 240, height: 24) :
                   CGRect(x: 330 + n * 160, y: 500, width: 100, height: 28)
        }
        var used = controls
        for control in controls {
            let area = try #require(Geometry.adjacent(to: control, size: size, screen: screen,
                                                       menu: menu, avoiding: used))
            #expect(!used.contains(where: { $0.intersects(area) }))
            used.append(area)
        }
        #expect(used.count == 8)
    }
    let full = Geometry.adjacent(to: CGRect(x: 490, y: 600, width: 96, height: 24),
                                 size: size, screen: screen, menu: false, avoiding: [screen])
    #expect(full == nil)
}
