import SwiftUI

/// The ordered path distinguishes both direction and the chosen transfer pattern.
struct FavoriteRoute: Identifiable, Hashable {
  let path: [Int]
  var id: [Int] { path }
  var from: Int { path[0] }
  var to: Int { path[path.count - 1] }

  init?(_ path: [Int]) {
    guard path.count >= 2, path.first != path.last,
      path.allSatisfy({ Network.byID[$0] != nil })
    else { return nil }
    self.path = path
  }

  func restoredTrip() -> Trip? {
    let fastest = Planner.trip(from, to)
    if fastest?.path == path { return fastest }
    let direct = Planner.trip(from, to, fewerChanges: true)
    return direct?.path == path ? direct : fastest
  }
}

@Observable
final class FavoriteRoutes {
  private let store: UserDefaults
  private let key = "favoriteRoutePaths"
  private(set) var items: [FavoriteRoute] = []

  init(store: UserDefaults = .standard) {
    self.store = store
    let paths = store.array(forKey: key) as? [[Int]] ?? []
    items = paths.compactMap(FavoriteRoute.init)
  }

  func contains(_ trip: Trip) -> Bool {
    items.contains { $0.path == trip.path }
  }

  func toggle(_ trip: Trip) {
    guard let item = FavoriteRoute(trip.path) else { return }
    if items.contains(item) {
      remove(item)
      return
    }
    items.insert(item, at: 0)
    save()
  }

  func remove(_ item: FavoriteRoute) {
    items.removeAll { $0 == item }
    save()
  }

  private func save() { store.set(items.map(\.path), forKey: key) }
}

struct RouteStar: View {
  @Environment(MetroModel.self) var model
  let trip: Trip
  var body: some View {
    let saved = model.routes.contains(trip)
    Button {
      model.routes.toggle(trip)
      UISelectionFeedbackGenerator().selectionChanged()
    } label: {
      Image(systemName: saved ? "star.fill" : "star").font(.title3)
        .foregroundStyle(saved ? Color.orange : Color.primary)
        .frame(width: 44, height: 44)
    }
    .buttonStyle(.borderless)
    .accessibilityLabel(saved ? "Убрать маршрут из избранного" : "Сохранить маршрут")
  }
}

struct SavedRouteRow: View {
  @Environment(MetroModel.self) var model
  let item: FavoriteRoute

  var body: some View {
    let closed = model.table.closed.contains(item.from) || model.table.closed.contains(item.to)
    HStack {
      Button {
        model.open(item)
      } label: {
        VStack(alignment: .leading, spacing: 6) {
          name(item.from)
          name(item.to)
          if closed {
            Text("Станция закрыта").font(.footnote).foregroundStyle(.orange)
          } else if let trip = item.restoredTrip() {
            Text("≈ \(trip.minutes) мин · \(trip.changeText)").font(.footnote)
              .foregroundStyle(.secondary).padding(.leading, 36)
          }
        }.padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
      }.buttonStyle(.plain).disabled(closed)
        .accessibilityLabel(
          "Избранный маршрут. \(Network.station(item.from).label) → \(Network.station(item.to).label)"
        )
      Button {
        model.routes.remove(item)
      } label: {
        Image(systemName: "star.fill").foregroundStyle(.orange).frame(width: 34, height: 44)
      }.buttonStyle(.borderless).accessibilityLabel("Убрать маршрут из избранного")
    }
    .swipeActions {
      Button("Убрать", systemImage: "star.slash", role: .destructive) { model.routes.remove(item) }
    }
  }

  private func name(_ id: Int) -> some View {
    HStack(spacing: 10) {
      LineBadge(id: id)
      Text(Network.station(id).label).font(.body.weight(.medium)).multilineTextAlignment(.leading)
    }
  }
}
