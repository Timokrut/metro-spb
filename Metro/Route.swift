import Foundation

struct Leg: Identifiable {
  let stops: [Int]
  let seconds: Int
  let elapsedBefore: Int
  // Use rounded arrival times, so the displayed steps add up to the trip total.
  var minutes: Int { Trip.rounded(elapsedBefore + seconds) - Trip.rounded(elapsedBefore) }
  var id: Int { start }
  var start: Int { stops.first! }
  var end: Int { stops.last! }
  var walking: Bool { start / 100 != end / 100 }
  var toward: Station { Network.direction(from: start, to: end) }
}

struct Trip {
  let path: [Int]
  let legs: [Leg]
  static func rounded(_ seconds: Int) -> Int { (seconds + 30) / 60 }
  var seconds: Int { legs.reduce(0) { $0 + $1.seconds } }
  var minutes: Int { Self.rounded(seconds) }
  var changes: Int { legs.filter(\.walking).count }
  var stopCount: Int { path.count - changes - 1 }
  var changeText: String {
    switch changes {
    case 0: "Без пересадок"
    case 1: "1 пересадка"
    default: "\(changes) пересадки"
    }
  }
  var summary: String {
    let steps = legs.map {
      let from = Network.station($0.start).label
      let to = Network.station($0.end).label
      if $0.walking { return "Переход на «\(to)» · \($0.minutes) мин" }
      return "Линия \($0.start/100) → \($0.toward.label)\n\(from) — \(to) · \($0.minutes) мин"
    }
    return (["Метро Петербурга · ≈ \(minutes) мин"] + steps).joined(separator: "\n\n")
  }
}

enum Planner {
  // Seconds between adjacent platforms, averaged across directions using
  // the 2026-10-01 last-train schedule. Split non-stop sections at closed platforms.
  static let durations: [[Int]] = [
    [150, 240, 120, 150, 180, 150, 150, 180, 150, 120, 120, 150, 120, 180, 180, 180, 150, 150],
    [210, 180, 150, 150, 180, 240, 120, 240, 120, 150, 135, 135, 150, 135, 135, 240, 150],
    [180, 210, 240, 240, 180, 210, 270, 240, 180, 180, 270],
    [300, 150, 120, 180, 180, 120, 180, 150],
    [180, 150, 180, 120, 210, 120, 120, 150, 180, 120, 150, 120, 180, 180],
    [180],
  ]
  static let edges: [Int: [Int: Int]] = {
    var edges: [Int: [Int: Int]] = [:]
    func link(_ a: Int, _ b: Int, _ time: Int) {
      edges[a, default: [:]][b] = time
      edges[b, default: [:]][a] = time
    }
    for (index, line) in Network.lines.enumerated() {
      for (offset, stop) in line.dropLast().enumerated() {
        link(stop.id, stop.id + 1, durations[index][offset])
      }
    }
    for hub in Network.hubs {
      for a in hub {
        for b in hub where a < b {
          link(a, b, a == 113 ? 120 : (a == 116 || a == 307 ? 300 : 240))
        }
      }
    }
    return edges
  }()

  static func trip(_ a: Int?, _ b: Int?, fewerChanges: Bool = false) -> Trip? {
    guard let a, let b, a != b, edges[a] != nil, edges[b] != nil else { return nil }
    var distances = [a: 0]
    var previous: [Int: Int] = [:]
    var visited: Set<Int> = []
    while let stop = distances.keys.filter({ !visited.contains($0) }).min(by: {
      (distances[$0]!, $0) < (distances[$1]!, $1)
    }) {
      if stop == b { break }
      visited.insert(stop)
      for (next, time) in edges[stop]! where !visited.contains(next) {
        let cost = distances[stop]! + time + (fewerChanges && stop / 100 != next / 100 ? 100000 : 0)
        if cost < distances[next, default: .max] {
          distances[next] = cost
          previous[next] = stop
        }
      }
    }
    var path = [b]
    while let before = previous[path.last!] { path.append(before) }
    guard path.last == a else { return nil }
    path.reverse()
    var legs: [Leg] = []
    var elapsed = 0
    for (start, end) in zip(path, path.dropFirst()) {
      let time = edges[start]![end]!
      if start / 100 == end / 100, let last = legs.last, !last.walking {
        legs.removeLast()
        legs.append(
          Leg(
            stops: last.stops + [end], seconds: last.seconds + time,
            elapsedBefore: last.elapsedBefore))
      } else {
        legs.append(Leg(stops: [start, end], seconds: time, elapsedBefore: elapsed))
      }
      elapsed += time
    }
    return Trip(path: path, legs: legs)
  }
}
