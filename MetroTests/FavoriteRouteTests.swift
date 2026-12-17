import XCTest

@testable import Metro

final class FavoriteRouteTests: XCTestCase {
  func testPersistenceAndDirection() throws {
    let suite = "MetroTest-" + UUID().uuidString
    let store = try XCTUnwrap(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let favorites = FavoriteRoutes(store: store)
    let trip = try XCTUnwrap(Planner.trip(209, 117))
    let back = try XCTUnwrap(Planner.trip(117, 209))
    favorites.toggle(trip)
    XCTAssertTrue(favorites.contains(trip))
    XCTAssertFalse(favorites.contains(back))
    favorites.toggle(back)
    let restored = FavoriteRoutes(store: store)
    XCTAssertEqual(restored.items.map(\.path), [back.path, trip.path])
    restored.toggle(back)
    XCTAssertEqual(restored.items.first?.restoredTrip()?.path, trip.path)
    restored.remove(try XCTUnwrap(restored.items.first))
    XCTAssertTrue(FavoriteRoutes(store: store).items.isEmpty)
  }

  func testInvalidPathsIgnored() {
    XCTAssertNil(FavoriteRoute([]))
    XCTAssertNil(FavoriteRoute([101]))
    XCTAssertNil(FavoriteRoute([101, 101]))
    XCTAssertNil(FavoriteRoute([101, 999]))
  }

  @MainActor func testReopenChosenVariant() throws {
    for a in Network.stations where !Timetable.bundled.closed.contains(a.id) {
      for b in Network.stations where !Timetable.bundled.closed.contains(b.id) {
        guard let fastest = Planner.trip(a.id, b.id),
          let other = Planner.trip(a.id, b.id, fewerChanges: true),
          fastest.changes != other.changes
        else { continue }
        let model = MetroModel()
        let saved = try XCTUnwrap(FavoriteRoute(other.path))
        model.open(saved)
        XCTAssertEqual(model.trip?.path, other.path)
        XCTAssertEqual(model.alternative?.path, fastest.path)
        XCTAssertEqual(saved.restoredTrip()?.path, other.path)
        return
      }
    }
    XCTFail("No route with a second transfer pattern")
  }
}
