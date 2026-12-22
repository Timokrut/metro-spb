import Foundation

struct Leg: Identifiable {
  let stops: [Int]
  let minutes: Int
  // Average wait is half a train interval. Keep half minutes until the trip is complete.
  var waitSeconds: Int { walking ? 0 : (start / 100 == 6 ? 210 : 90) }
  var seconds: Int { minutes * 60 + waitSeconds }
  var id: Int { start }
  var start: Int { stops.first! }
  var end: Int { stops.last! }
  var walking: Bool { start / 100 != end / 100 }
  var toward: Station { Network.direction(from: start, to: end) }
}

struct Trip {
  let legs: [Leg]
  var path: [Int] { [legs[0].start] + legs.flatMap { $0.stops.dropFirst() } }
  var waitingMinutes: Int { Self.rounded(legs.reduce(0) { $0 + $1.waitSeconds }) }
  var waitingText: String {
    let label = legs.filter { !$0.walking }.count == 1 ? "Ожидание поезда" : "Ожидание поездов"
    return "\(label) · ≈ \(waitingMinutes) мин"
  }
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
    var header = "Метро Петербурга · ≈ \(minutes) мин"
    if waitingMinutes > 0 { header += "\n\(waitingText)" }
    return ([header] + steps).joined(separator: "\n\n")
  }
}

enum Planner {
  // Estimated cumulative riding seconds in Network.lines order, fitted to rounded
  // Yandex Metro rides from termini, adjacent stops and transfer hubs. Split the
  // non-stop sections at 212 and 215. Round only a complete uninterrupted ride.
  static let offsets: [[Int]] = [
    [
      0, 215, 430, 550, 680, 860, 1060, 1215, 1380, 1560, 1680, 1800, 1920, 2040, 2220, 2460, 2580,
      2760, 2880,
    ],
    [
      0, 195, 340, 520, 700, 880, 1090, 1210, 1440, 1560, 1700, 1840, 1980, 2110, 2260, 2410, 2680,
      2860,
    ],
    [0, 240, 480, 720, 960, 1140, 1320, 1560, 1740, 1980, 2160, 2400],
    [0, 360, 600, 720, 840, 1020, 1200, 1360, 1540],
    [0, 240, 420, 600, 720, 920, 1060, 1220, 1380, 1500, 1680, 1860, 1980, 2160, 2320],
    [0, 180],
  ]

  private static func walkMinutes(_ a: Int, _ b: Int) -> Int {
    switch min(a, b) {
    case 113: 2
    case 209, 210: 4
    default: 3
    }
  }

  // One edge represents a whole train ride or a walk between platforms.
  static let connections: [Int: [Leg]] = {
    var result: [Int: [Leg]] = [:]
    for (index, line) in Network.lines.enumerated() {
      let times = offsets[index]
      for (i, start) in line.enumerated() {
        var legs = Network.connections(start.id).map {
          Leg(stops: [start.id, $0], minutes: walkMinutes(start.id, $0))
        }
        for (j, end) in line.enumerated() where i != j {
          let stops = Array(stride(from: start.id, through: end.id, by: i < j ? 1 : -1))
          legs.append(Leg(stops: stops, minutes: Trip.rounded(abs(times[i] - times[j]))))
        }
        result[start.id] = legs
      }
    }
    return result
  }()

  private struct State: Hashable {
    let station: Int
    let arrivedByTrain: Bool
    // Keep both arrival fractions. A later boarding can turn a 30-second
    // advantage into a tie in displayed minutes, where fewer changes win.
    let remainder: Int
  }

  static func trip(_ a: Int?, _ b: Int?, fewerChanges: Bool = false) -> Trip? {
    guard let a, let b, a != b, connections[a] != nil, connections[b] != nil else { return nil }
    let origin = State(station: a, arrivedByTrain: false, remainder: 0)
    typealias Cost = (seconds: Int, changes: Int)
    func rank(_ cost: Cost, _ state: State) -> (Int, Int, Int) {
      // Prefer fewer changes if the displayed arrival minute is the same.
      let time = state.station == b ? Trip.rounded(cost.seconds) * 60 : cost.seconds
      return fewerChanges
        ? (cost.changes, time, state.station)
        : (time, cost.changes, state.station)
    }
    var pending: [State: Cost] = [origin: (0, 0)]
    var previous: [State: (State, Leg)] = [:]
    var visited: Set<State> = []
    while let (state, cost) = pending.min(by: { rank($0.value, $0.key) < rank($1.value, $1.key) }) {
      if state.station == b {
        var cursor = state
        var legs: [Leg] = []
        while let (before, leg) = previous[cursor] {
          legs.append(leg)
          cursor = before
        }
        return Trip(legs: legs.reversed())
      }
      pending[state] = nil
      visited.insert(state)
      for leg in connections[state.station]! {
        // Stay on the train until a transfer or the destination. Splitting a ride
        // into multiple legs would charge a second wait and round twice.
        if !leg.walking && (state.arrivedByTrain || (leg.end != b && !hubs.contains(leg.end))) {
          continue
        }
        let newCost: Cost = (cost.seconds + leg.seconds, cost.changes + (leg.walking ? 1 : 0))
        let next = State(
          station: leg.end, arrivedByTrain: !leg.walking, remainder: newCost.seconds % 60)
        if visited.contains(next) { continue }
        if let old = pending[next], rank(old, next) <= rank(newCost, next) { continue }
        pending[next] = newCost
        previous[next] = (state, leg)
      }
    }
    return nil
  }

  private static let hubs = Set(Network.hubs.joined())
}
