import XCTest

@testable import Metro

final class PlannerTests: XCTestCase {
  func testNetwork() throws {
    XCTAssertEqual(Network.byID.count, 75)
    for (i, line) in Network.lines.enumerated() {
      XCTAssertEqual(line.count - 1, Planner.durations[i].count)
      for station in line {
        XCTAssertEqual(station.line, i + 1)
        let edges = try XCTUnwrap(Planner.edges[station.id])
        for (to, minutes) in edges {
          XCTAssertEqual(minutes, Planner.edges[to]?[station.id])
          XCTAssertGreaterThan(minutes, 0)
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

  func testRoundOnceAcrossTransfers() {
    let trip = Trip(
      path: [109, 110, 306, 305],
      legs: [
        Leg(stops: [109, 110], seconds: 150, elapsedBefore: 0),
        Leg(stops: [110, 306], seconds: 240, elapsedBefore: 150),
        Leg(stops: [306, 305], seconds: 150, elapsedBefore: 390),
      ])
    XCTAssertEqual(trip.seconds, 540)
    XCTAssertEqual(trip.minutes, 9)
    XCTAssertEqual(trip.legs.map(\.minutes), [3, 4, 2])
  }

  func testEveryOpenPair() throws {
    let open = Network.stations.map(\.id).filter { !Timetable.bundled.closed.contains($0) }
    for a in open {
      for b in open where a != b {
        let result = try XCTUnwrap(Planner.trip(a, b))
        XCTAssertEqual(result.path.first, a)
        XCTAssertEqual(result.path.last, b)
        XCTAssertEqual(Set(result.path).count, result.path.count)
        XCTAssertEqual(result.legs.map(\.minutes).reduce(0, +), result.minutes)
        let seconds = zip(result.path, result.path.dropFirst()).reduce(0) {
          $0 + Planner.edges[$1.0]![$1.1]!
        }
        XCTAssertEqual(result.seconds, seconds)
        XCTAssertEqual(result.minutes, (seconds + 30) / 60)
        XCTAssertTrue(result.minutes > 0)
        for leg in result.legs where !leg.walking {
          XCTAssertTrue(
            Timetable.bundled.entries[leg.start]!.trains.contains { $0.toward == leg.toward.id })
        }
      }
    }
  }
}
