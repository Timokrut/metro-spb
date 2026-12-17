import XCTest

@testable import Metro

final class DiagramTests: XCTestCase {
  func testLineFourBendsSoutheastAfterNovocherkasskaya() {
    let points = Network.lines[3].suffix(4)
    for (a, b) in zip(points, points.dropFirst()) {
      XCTAssertGreaterThan(b.x, a.x)
      XCTAssertGreaterThan(b.y, a.y)
    }
    XCTAssertLessThan(Network.station(406).y, Network.station(405).y)
    XCTAssertGreaterThan(Network.station(404).y, Network.station(405).y)
  }

  func testLabelsKeepToOneSide() {
    for range in [
      101...110, 114...119, 201...209, 212...218, 301...303, 308...312, 406...409, 501...505,
      509...515,
    ] {
      XCTAssertEqual(Set(range.map { Network.station($0).dx > 0 }).count, 1)
    }
  }

  func testTransferNames() {
    XCTAssertEqual(
      Network.underlined, Set([110, 306, 111, 403, 112, 508, 116, 602, 209, 305, 210, 402, 507]))
  }
}
