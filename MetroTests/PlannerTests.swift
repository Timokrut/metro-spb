import XCTest

@testable import Metro

final class PlannerTests: XCTestCase {
  func testNetwork() throws {
    XCTAssertEqual(Network.byID.count, 75)
    for (i, line) in Network.lines.enumerated() {
      XCTAssertEqual(line.count, Planner.offsets[i].count)
      for station in line {
        XCTAssertEqual(station.line, i + 1)
        let legs = try XCTUnwrap(Planner.connections[station.id])
        XCTAssertEqual(legs.count, line.count - 1 + Network.connections(station.id).count)
        for leg in legs {
          let reverse = Planner.connections[leg.end]?.first { $0.end == station.id }
          XCTAssertEqual(leg.minutes, reverse?.minutes)
          XCTAssertGreaterThan(leg.minutes, 0)
        }
      }
      let trip = try XCTUnwrap(Planner.trip(line.first!.id, line.last!.id, fewerChanges: true))
      XCTAssertEqual(trip.changes, 0)
      XCTAssertEqual(trip.path, line.map(\.id))
    }
  }
  func testTransferAndReturn() throws {
    let forward = try XCTUnwrap(Planner.trip(601, 117))
    XCTAssertEqual(forward.path, [601, 602, 116, 117])
    XCTAssertEqual(forward.changes, 1)
    XCTAssertEqual(forward.legs.count, 3)
    XCTAssertEqual(forward.legs.last?.toward.id, 119)
    let back = try XCTUnwrap(Planner.trip(117, 601))
    XCTAssertEqual(back.path, forward.path.reversed())
    XCTAssertEqual(forward.minutes, back.minutes)
    XCTAssertEqual(back.legs.first?.toward.id, 101)
    XCTAssertNil(Planner.trip(101, 101))
    XCTAssertNil(Planner.trip(101, nil))
  }
  func testHub() {
    for (a, b) in [(210, 402), (402, 507), (507, 210)] {
      XCTAssertEqual(Planner.trip(a, b)?.legs.count, 1)
      XCTAssertTrue(Planner.trip(a, b)?.legs.first?.walking == true)
    }
    XCTAssertTrue(Network.station(217).matches("звезд"))
    XCTAssertTrue(Network.station(110).matches("московский вокзал"))
  }

  func testYandexMetroRidingMinutes() throws {
    // Uninterrupted rides in minutes, excluding the displayed train interval.
    let fromTerminus: [[Int?]] = [
      [4, 7, 9, 11, 14, 18, 20, 23, 26, 28, 30, 32, 34, 37, 41, 43, 46, 48],
      [3, 6, 9, 12, 15, 18, 20, 24, 26, 28, nil, 33, 35, nil, 40, 45, 48],
      [4, 8, 12, 16, 19, 22, 26, 29, 33, 36, 40],
      [6, 10, 12, 14, 17, 20, 23, 26],
      [4, 7, 10, 12, 15, 18, 20, 23, 25, 28, 31, 33, 36, 39],
      [3],
    ]
    let adjacent = [
      [4, 4, 2, 2, 3, 3, 3, 3, 3, 2, 2, 2, 2, 3, 4, 2, 3, 2],
      [3, 2, 3, 3, 3, 4, 2, 4, 2, 2, 5, 2, 5, 5, 3],
      [4, 4, 4, 4, 3, 3, 4, 3, 4, 3, 4],
      [6, 4, 2, 2, 3, 3, 3, 3],
    ]
    var rides = [
      (211, 218, 19), (210, 218, 22), (209, 218, 24), (508, 515, 18), (506, 507, 2),
      (102, 119, 44), (110, 119, 22), (112, 119, 18), (110, 113, 6), (110, 116, 15),
      (111, 116, 13), (113, 116, 9), (211, 214, 7), (211, 216, 12), (211, 217, 16),
      (209, 211, 4), (209, 216, 16), (209, 217, 21), (210, 216, 14), (210, 217, 19),
      (213, 218, 15), (214, 218, 13), (216, 218, 8), (305, 307, 6), (305, 312, 24),
      (306, 312, 21), (307, 312, 18), (402, 409, 20), (402, 405, 8),
    ]
    for (index, times) in fromTerminus.enumerated() {
      let start = Network.lines[index][0].id
      for (offset, minutes) in times.enumerated() {
        if let minutes { rides.append((start, start + offset + 1, minutes)) }
      }
    }
    for (index, times) in adjacent.enumerated() {
      let ids = Network.lines[index].map(\.id).filter { $0 != 212 && $0 != 215 }
      for (i, minutes) in times.enumerated() {
        rides.append((ids[i], ids[i + 1], minutes))
      }
    }
    for (a, b, minutes) in rides {
      let trip = try XCTUnwrap(Planner.trip(a, b))
      XCTAssertEqual(trip.minutes - trip.waitingMinutes, minutes, "\(a) → \(b)")
    }
  }

  func testYandexMetroReferenceTrips() throws {
    // Displayed totals in the route cards, including train waits.
    let references = [
      (101, 119, 50), (201, 218, 50), (301, 312, 42),
      (401, 409, 28), (501, 515, 41), (601, 602, 7),
      (102, 103, 6), (211, 218, 21), (211, 217, 18), (508, 515, 20),
      (109, 307, 12), (112, 404, 10), (111, 509, 11), (117, 601, 13),
      (208, 304, 15), (209, 401, 15), (401, 506, 14), (209, 506, 11),
      (308, 406, 13), (209, 117, 20), (101, 218, 56), (119, 201, 49),
      (409, 301, 40), (409, 119, 42), (101, 201, 65), (601, 201, 52),
      (515, 601, 45), (301, 515, 52),
    ]
    for (a, b, minutes) in references {
      XCTAssertEqual(Planner.trip(a, b)?.minutes, minutes, "\(a) → \(b)")
      XCTAssertEqual(Planner.trip(b, a)?.minutes, minutes, "\(b) → \(a)")
    }
    XCTAssertEqual(Planner.trip(101, 201)?.changes, 1)
  }

  func testWaitOnlyWhenBoarding() throws {
    for (a, b, minutes) in [
      (110, 306, 3), (111, 403, 3), (112, 508, 3), (113, 211, 2),
      (116, 602, 3), (209, 305, 4), (210, 402, 4), (402, 507, 3), (210, 507, 4), (307, 405, 3),
    ] {
      let walk = try XCTUnwrap(Planner.trip(a, b))
      XCTAssertEqual(walk.minutes, minutes)
      XCTAssertEqual(walk.waitingMinutes, 0)
      XCTAssertFalse(walk.summary.contains("Ожидание"))
    }
    XCTAssertEqual(Planner.trip(110, 307)?.waitingMinutes, 2)
    XCTAssertEqual(Planner.trip(307, 110)?.waitingMinutes, 2)
    let trip = try XCTUnwrap(Planner.trip(101, 218))
    XCTAssertEqual(trip.legs.map(\.minutes), [32, 2, 19])
    XCTAssertEqual(trip.waitingMinutes, 3)
    XCTAssertTrue(trip.summary.contains(trip.waitingText))
    let twoChanges = try XCTUnwrap(Planner.trip(601, 201))
    XCTAssertEqual(twoChanges.legs.map(\.minutes), [3, 3, 9, 2, 28])
    XCTAssertEqual(twoChanges.waitingMinutes, 7)
    XCTAssertEqual(twoChanges.seconds, 3090)
  }

  func testEveryOpenPair() throws {
    let open = Network.stations.map(\.id).filter { !Timetable.bundled.closed.contains($0) }
    for a in open {
      for b in open where a != b {
        let result = try XCTUnwrap(Planner.trip(a, b))
        let direct = try XCTUnwrap(Planner.trip(a, b, fewerChanges: true))
        XCTAssertLessThanOrEqual(result.minutes, direct.minutes)
        if result.minutes == direct.minutes {
          XCTAssertEqual(result.changes, direct.changes, "\(a) → \(b)")
        }
        XCTAssertEqual(result.path.first, a)
        XCTAssertEqual(result.path.last, b)
        XCTAssertEqual(Set(result.path).count, result.path.count)
        let travel = result.legs.map(\.minutes).reduce(0, +)
        let waits = result.legs.filter { !$0.walking }.map { $0.start / 100 == 6 ? 210 : 90 }
        XCTAssertEqual(travel + result.waitingMinutes, result.minutes)
        XCTAssertEqual(result.seconds, travel * 60 + waits.reduce(0, +))
        XCTAssertEqual(result.minutes, (result.seconds + 30) / 60)
        for (from, to) in zip(result.path, result.path.dropFirst()) {
          XCTAssertTrue(abs(from - to) == 1 || Network.connections(from).contains(to))
        }
        XCTAssertTrue(result.minutes > 0)
        for leg in result.legs where !leg.walking {
          XCTAssertTrue(
            Timetable.bundled.entries[leg.start]!.trains.contains { $0.toward == leg.toward.id })
        }
      }
    }
  }
}
