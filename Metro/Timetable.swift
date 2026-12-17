import Foundation

enum Petersburg {
  static let calendar: Calendar = {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = TimeZone(identifier: "Europe/Moscow")!
    return value
  }()
  static func even(_ date: Date) -> Bool { calendar.component(.day, from: date).isMultiple(of: 2) }
  static func minutes(_ value: String) -> Int {
    let parts = value.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2 else { return -1 }
    return parts[0] * 60 + parts[1]
  }
}

struct Hall: Codable, Hashable, Identifiable {
  let id: Int
  let title: String
  let odd, even, entrance, exit: String

  var comment: String? {
    switch id {
    case 46: return "Открыт только в дни массовых мероприятий на стадионе."
    case 62, 64: return "По выходным и праздникам вход и выход через соседнюю станцию."
    default: return nil
    }
  }

  func isOpen(at date: Date) -> Bool? {
    guard id != 46 else { return nil }
    let now =
      Petersburg.calendar.component(.hour, from: date) * 60
      + Petersburg.calendar.component(.minute, from: date)
    let closing = Petersburg.minutes(entrance)
    if id == 62 || id == 64 {
      if Petersburg.calendar.isDateInWeekend(date) { return false }
    }
    let opening = Petersburg.minutes(Petersburg.even(date) ? even : odd)
    return closing < opening ? (now >= opening || now < closing) : (now >= opening && now < closing)
  }
}

struct Service: Codable, Hashable, Identifiable {
  let toward: Int
  let odd, even, last: String
  var id: Int { toward }
}

struct Hours: Codable {
  var halls: [Hall] = []
  var trains: [Service] = []
  var closed: Bool { halls.isEmpty }
}

struct Timetable: Codable {
  let date: Date
  let entries: [Int: Hours]
  static let source = URL(string: "https://metro.spb.ru/rejimrabotystancii.html")!
  static let cache = URL.applicationSupportDirectory.appending(path: "schedule-v1.json")
  static let columns = [
    [101, 119], [201, 218], [312, 301], [401, 409], [501, 515], [602, 601],
  ]
  static let bundledRows: [[String]] = {
    guard let url = Bundle.main.url(forResource: "Timetable", withExtension: "tsv"),
      let text = try? String(contentsOf: url, encoding: .utf8)
    else { return [] }
    return text.split(whereSeparator: \.isNewline).map {
      $0.split(separator: "\t").map(String.init)
    }
  }()
  static let bundled = Timetable(
    date: Date(timeIntervalSince1970: 1_797_505_200), entries: decode(bundledRows))
  static func local() -> Timetable {
    guard let data = try? Data(contentsOf: cache),
      let update = try? JSONDecoder().decode(Timetable.self, from: data),
      update.date > bundled.date, update.entries.count == Network.stations.count
    else { return bundled }
    return update
  }
  var closed: Set<Int> { Set(entries.compactMap { $1.closed ? $0 : nil }) }
  static func decode(_ rows: [[String]]) -> [Int: Hours] {
    var entries = [Int: Hours]()
    for row in rows {
      guard [4, 6, 12].contains(row.count), let id = Int(row[1]), let number = Int(row[0]),
        Network.byID[id] != nil
      else { return [:] }
      var record = entries[id] ?? Hours()
      guard row.count > 4 else {
        entries[id] = record
        continue
      }
      func time(_ t: String) -> String { t.count == 4 ? "0" + t : t }
      let opens = row[3].components(separatedBy: "/")
      record.halls.append(
        Hall(
          id: number, title: row[2] == "-" ? "" : row[2], odd: time(opens[0]),
          even: time(opens.last!), entrance: time(row[4]), exit: time(row[5])))
      if row.count == 12 && record.trains.isEmpty {
        for (i, terminal) in columns[id / 100 - 1].enumerated() where terminal != id {
          record.trains.append(
            Service(
              toward: terminal, odd: time(row[6 + i * 2]), even: time(row[7 + i * 2]),
              last: time(row[10 + i])))
        }
      }
      entries[id] = record
    }
    return entries
  }

  static func download() async throws -> Timetable {
    let request = URLRequest(
      url: source, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 16)
    let (data, response) = try await URLSession.shared.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200,
      let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251)
    else { throw URLError(.badServerResponse) }
    let table = Timetable(date: Date(), entries: try TableReader.parse(html))
    try FileManager.default.createDirectory(
      at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(table).write(to: cache, options: .atomic)
    return table
  }
}

// The public table uses merged cells both for line headings and for shared platforms.
enum TableReader {
  struct Cell {
    let value: String
    let span: Int
    let depth: Int
  }
  private static func groups(_ pattern: String, in text: String) -> [[String]] {
    guard
      let regex = try? NSRegularExpression(
        pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators])
    else { return [] }
    let input = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: input.length)).map { match in
      (0..<match.numberOfRanges).map { input.substring(with: match.range(at: $0)) }
    }
  }
  static func rows(_ html: String) -> [[String]] {
    var pending = [Int: (Int, String)]()
    var rows = [[String]]()
    for match in groups(#"<tr\b[^>]*>(.*?)</tr\s*>"#, in: html) {
      let cells = groups(#"<t[hd]\b([^>]*)>(.*?)</t[hd]\s*>"#, in: match[1]).map { m in
        func number(_ key: String) -> Int {
          let raw = groups(key + #"\s*=\s*["']?(\d+)"#, in: m[1]).first?[1] ?? "1"
          return min(32, max(1, Int(raw) ?? 1))
        }
        let clean = m[2].replacingOccurrences(of: "<[^>]*>", with: " ", options: .regularExpression)
          .replacingOccurrences(
            of: #"&(?:nbsp|#160|#xA0|quot|laquo|raquo|ndash|mdash|shy);"#, with: " ",
            options: .regularExpression
          )
          .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
          .trimmingCharacters(in: .whitespacesAndNewlines)
        return Cell(value: clean, span: number("colspan"), depth: number("rowspan"))
      }
      var row = [String]()
      func appendShared() {
        while let (left, value) = pending.removeValue(forKey: row.count) {
          if left > 1 { pending[row.count] = (left - 1, value) }
          row.append(value)
        }
      }
      for cell in cells {
        appendShared()
        for _ in 0..<cell.span {
          if cell.depth > 1 { pending[row.count] = (cell.depth - 1, cell.value) }
          row.append(cell.value)
        }
      }
      appendShared()
      if row.count >= 3 { rows.append(row) }
    }
    return rows
  }

  // Refuse a changed numbering scheme, incomplete rows or reversed columns.
  // This also keeps hall-specific notices attached to their correct entrances.
  static func parse(_ html: String) throws -> [Int: Hours] {
    let error = URLError(.cannotParseResponse)
    func key(_ text: String) -> String {
      text.lowercased().replacingOccurrences(of: "ё", with: "е").filter(\.isLetter)
    }
    let original = Timetable.bundledRows
    var updated = original
    var seen = Set<Int>()
    var line = 0
    for row in rows(html) {
      let names = row.suffix(2).map(key)
      if let direction = Timetable.columns.first(where: {
        $0.map { key(Network.station($0).label) } == names
      }) {
        line = direction[0] / 100
        continue
      }
      guard let number = Int(row[0]), (1...86).contains(number), row.count >= 5 else { continue }
      let index = number - 1
      guard original.indices.contains(index), let id = Int(original[index][1]),
        id / 100 == line, key(row[1]).contains(key(Network.station(id).label))
      else { continue }
      if row[2].lowercased().contains("реконструк") {
        updated[index] = Array(original[index].prefix(3)) + ["-"]
        seen.insert(number)
        continue
      }
      let values = row.dropFirst(2).map {
        groups(#"\b(?:[01]?\d|2[0-3]):[0-5]\d\b"#, in: $0).first?.first ?? ""
      }
      guard values.count == 9, !values.contains("") else { throw error }
      if seen.contains(number) {
        guard updated[index].count == 12 else { throw error }
        updated[index][3] += "/" + values[0]
      } else {
        updated[index] = Array(original[index].prefix(3)) + values
        seen.insert(number)
      }
    }
    let entries = Timetable.decode(updated)
    guard seen.count == 86, entries.count == Network.stations.count,
      entries.values.allSatisfy({ $0.closed || !$0.trains.isEmpty })
    else { throw error }
    return entries
  }
}
