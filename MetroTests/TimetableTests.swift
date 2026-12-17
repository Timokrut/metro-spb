import XCTest

@testable import Metro

final class TimetableTests: XCTestCase {
  let table = Timetable.bundled
  func testAllPlatforms() throws {
    XCTAssertEqual(table.entries.count, 75)
    XCTAssertEqual(table.closed, [212, 215])
    XCTAssertEqual(table.entries.values.flatMap(\.halls).count, 84)
    for station in Network.stations where !table.closed.contains(station.id) {
      let entry = try XCTUnwrap(table.entries[station.id])
      XCTAssertFalse(entry.halls.isEmpty)
      let expected = Timetable.columns[station.line - 1].filter { $0 != station.id }
      XCTAssertEqual(entry.trains.map(\.toward), expected)
      for train in entry.trains {
        XCTAssertTrue((0...59).contains(Petersburg.minutes(train.last)))
        XCTAssertTrue((300...390).contains(Petersburg.minutes(train.odd)))
        XCTAssertTrue((300...390).contains(Petersburg.minutes(train.even)))
      }
    }
  }
  func testDirectionAndMultipleHalls() {
    XCTAssertEqual(table.entries[209]?.halls.map(\.entrance), ["23:00", "00:28"])
    XCTAssertEqual(table.entries[209]?.trains.map(\.last), ["00:27", "00:31"])
    XCTAssertEqual(table.entries[305]?.trains.map(\.toward), [312, 301])
    XCTAssertEqual(table.entries[305]?.trains.map(\.last), ["00:24", "00:35"])
    XCTAssertEqual(table.entries[601]?.trains.first?.last, "00:08")
    XCTAssertEqual(table.entries[602]?.trains.first?.last, "00:15")
    XCTAssertEqual(table.entries[202]?.halls.first?.even, "05:39")
    XCTAssertEqual(table.entries[303]?.halls.first?.odd, "05:45")
  }
  func testLocalTime() throws {
    let hall = try XCTUnwrap(table.entries[303]?.halls.first)
    func open(_ day: Int, _ hour: Int, _ minute: Int) -> Bool? {
      hall.isOpen(
        at: Petersburg.calendar.date(
          from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!)
    }
    XCTAssertEqual(open(17, 0, 34), true)
    XCTAssertEqual(open(17, 0, 35), false)
    XCTAssertEqual(open(17, 5, 40), false)
    XCTAssertEqual(open(18, 5, 40), true)
  }
  func testReader() throws {
    XCTAssertThrowsError(try TableReader.parse("<p>Недоступно</p>"))
    let merged =
      "<tr><td rowspan='2'>A</td><td colspan='2'>B</td></tr><tr><td>C</td><td>D</td></tr>"
    XCTAssertEqual(TableReader.rows(merged), [["A", "B", "B"], ["A", "C", "D"]])
    var xml = ""
    var lastLine = 0
    for row in Timetable.bundledRows {
      let station = Network.station(Int(row[1])!)
      if station.line != lastLine {
        lastLine = station.line
        xml +=
          "<tr><td></td>"
          + Timetable.columns[lastLine - 1].map { "<td>" + Network.station($0).label + "</td>" }
          .joined() + "</tr>"
      }
      let times =
        row.count == 4
        ? Array(repeating: "Станция закрыта на реконструкцию", count: 9)
        : Array(row.dropFirst(3)) + (row.count == 6 ? Array(repeating: "05:00", count: 6) : [])
      for opening in row[3].split(separator: "/") {
        var fields = times
        if row.count > 4 { fields[0] = String(opening) }
        xml +=
          "<tr>" + ([row[0], station.label] + fields).map { "<td>" + $0 + "</td>" }.joined()
          + "</tr>"
      }
    }
    let parsed = try TableReader.parse(xml)
    XCTAssertEqual(parsed[303]?.halls, table.entries[303]?.halls)
    XCTAssertEqual(parsed[401]?.trains, table.entries[401]?.trains)
    XCTAssertTrue(parsed[212]?.closed == true)
  }
}
