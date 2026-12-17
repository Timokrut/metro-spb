import SwiftUI

@main
struct MetroApp: App {
  @State private var model = MetroModel()
  var body: some Scene {
    WindowGroup { HomeView().environment(model) }
  }
}

enum Panel: Identifiable {
  case search(Bool)
  case station(Int)
  case saved, info, route
  var id: String { String(describing: self) }
}

@Observable
final class MetroModel {
  let routes = FavoriteRoutes()
  var table = Timetable.local()
  var panel: Panel?
  private(set) var from: Int?
  private(set) var to: Int?
  private(set) var trip: Trip?
  private(set) var alternative: Trip?
  var focus = 0
  var recent = (UserDefaults.standard.array(forKey: "recent") as? [Int] ?? []).filter {
    Network.byID[$0] != nil
  }
  var stars = Set(
    (UserDefaults.standard.array(forKey: "stars") as? [Int] ?? []).filter {
      Network.byID[$0] != nil
    })
  var path: [Int] { trip?.path ?? [from, to].compactMap { $0 } }
  func action(_ id: Int, _ action: Selection) {
    switch action {
    case .details:
      remember(id)
      panel = .station(id)
    case .from, .to:
      if table.closed.contains(id) {
        panel = .station(id)
        return
      }
      if action == .from {
        from = id
        if id == to { to = nil }
      } else {
        to = id
        if id == from { from = nil }
      }
      remember(id)
      recalculate()
      panel = nil
    case .favorite:
      if !stars.insert(id).inserted { stars.remove(id) }
      UserDefaults.standard.set(Array(stars), forKey: "stars")
      UISelectionFeedbackGenerator().selectionChanged()
    }
  }
  func remember(_ id: Int) {
    recent = Array(([id] + recent.filter { $0 != id }).prefix(6))
    UserDefaults.standard.set(recent, forKey: "recent")
  }
  func recalculate() {
    trip = Planner.trip(from, to)
    let other = Planner.trip(from, to, fewerChanges: true)
    alternative = other?.changes != trip?.changes ? other : nil
    focus = (focus / 2 + 1) * 2
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
  }
  func open(_ item: FavoriteRoute) {
    guard !table.closed.contains(item.from), !table.closed.contains(item.to) else { return }
    from = item.from
    to = item.to
    recalculate()
    if alternative?.path == item.path { switchTrip() }
    panel = nil
  }

  func reverse() {
    (from, to) = (to, from)
    recalculate()
  }
  func reset() {
    from = nil
    to = nil
    recalculate()
  }
  func switchTrip() {
    guard alternative != nil else { return }
    (trip, alternative) = (alternative, trip)
    focus += 2
  }
}

struct LineBadge: View {
  let id: Int
  var body: some View {
    Text(String(id / 100)).font(.subheadline.weight(.bold)).foregroundStyle(.white)
      .frame(width: 26, height: 26).background(
        Color(uiColor: Palette.lines[id / 100]), in: Circle()
      )
      .accessibilityLabel("Линия \(id/100)")
  }
}

extension View {
  func floating(radius: CGFloat = 26) -> some View {
    self.background(.regularMaterial, in: RoundedRectangle(cornerRadius: radius))
      .background(
        Color(uiColor: .systemBackground).opacity(0.85), in: RoundedRectangle(cornerRadius: radius)
      )
      .shadow(color: .black.opacity(0.10), radius: 12, y: 4)
      .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
  }
}

struct HomeView: View {
  @State private var highlighted: Int?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(MetroModel.self) var model
  var body: some View {
    @Bindable var model = model
    ZStack {
      Diagram(
        path: model.path, destinationOnly: model.from == nil, favorites: model.stars,
        closed: model.table.closed, highlighted: $highlighted,
        focus: model.focus, action: model.action
      )
      .ignoresSafeArea().accessibilityHidden(true)
      VStack {
        LinearGradient(
          colors: [
            Color(uiColor: Palette.paper), Color(uiColor: Palette.paper).opacity(0.92), .clear,
          ], startPoint: .top, endPoint: .bottom
        ).frame(height: 155)
        Spacer()
        LinearGradient(
          colors: [.clear, Color(uiColor: Palette.paper).opacity(0.95)], startPoint: .top,
          endPoint: .bottom
        ).frame(height: 180)
      }.ignoresSafeArea().allowsHitTesting(false)
      VStack(spacing: 12) {
        HStack(spacing: 10) {
          Button {
            model.panel = .info
          } label: {
            HStack(spacing: 9) {
              Image("Mark").resizable().frame(width: 29, height: 29).clipShape(
                RoundedRectangle(cornerRadius: 8))
              Text("Санкт-Петербург").font(.subheadline.bold())
            }.padding(.leading, 9).padding(.trailing, 16).frame(height: 48).floating()
          }.accessibilityLabel("Санкт-Петербург. О приложении и расписании")
          Spacer()
          circle("star", "Избранное") { model.panel = .saved }
        }
        Spacer()
        if let highlighted {
          StationActions(id: highlighted) { self.highlighted = nil }
            .transition(.opacity)
        } else {
          HStack {
            if !model.path.isEmpty { circle("xmark", "Сбросить маршрут") { model.reset() } }
            Spacer()
            circle(
              model.path.isEmpty
                ? (model.focus % 2 == 1
                  ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                : "scope", model.path.isEmpty ? "Изменить масштаб схемы" : "Показать маршрут"
            ) { model.focus += 1 }
          }
          VStack(spacing: 0) {
            HStack(spacing: 10) {
              VStack(spacing: 0) {
                input(true)
                Divider().padding(.leading, 40)
                input(false)
              }.overlay(alignment: .leading) {
                VStack(spacing: 4) {
                  ForEach(0..<3) { _ in
                    Circle().fill(.secondary.opacity(0.5)).frame(width: 3, height: 3)
                  }
                }.frame(width: 26)
              }
              VStack(spacing: 4) {
                if let trip = model.trip { RouteStar(trip: trip) }
                Button(action: model.reverse) {
                  Image(systemName: "arrow.up.arrow.down").font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(Color(uiColor: .secondarySystemFill), in: Circle())
                }.accessibilityLabel("Поменять станции местами")
              }
            }
            if let trip = model.trip {
              Button {
                model.panel = .route
              } label: {
                HStack {
                  Text("≈ \(trip.minutes) мин").font(.title3.bold())
                  Text(trip.changeText).font(.subheadline.weight(.medium)).foregroundStyle(
                    .white.opacity(0.88))
                  Spacer()
                  Image(systemName: "chevron.right").font(.footnote.bold())
                }.foregroundStyle(.white).padding(.horizontal, 17).frame(minHeight: 54)
                  .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 18))
              }.padding(.top, 5).padding(.bottom, 4)
            }
          }.padding(.horizontal, 16).padding(.vertical, 8).floating(radius: 30)
        }
      }.padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 8).buttonStyle(.plain)
    }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: highlighted)
    .onChange(of: model.panel?.id) { _, panel in if panel != nil { highlighted = nil } }
    .sheet(item: $model.panel) { panel in
      NavigationStack {
        Group {
          switch panel {
          case .search(let start): StationList(start: start)
          case .saved: StationList(start: nil)
          case .station(let id): StationView(id: id)
          case .info: AboutView()
          case .route: RouteView()
          }
        }.toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("Закрыть", systemImage: "xmark") { model.panel = nil }.labelStyle(.iconOnly)
          }
        }.navigationDestination(for: Int.self) { StationView(id: $0) }
      }
      .presentationDragIndicator(.visible)
      .presentationDetents(detents(panel))
      .presentationBackground(Color(uiColor: .systemBackground))
    }
  }
  func detents(_ panel: Panel) -> Set<PresentationDetent> {
    switch panel {
    case .search, .route: [.large]
    case .station: [.height(560), .large]
    default: [.medium, .large]
    }
  }
  func circle(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: icon).font(.system(size: 19, weight: .semibold)).frame(
        width: 48, height: 48
      ).floating()
    }.accessibilityLabel(title)
  }
  func input(_ start: Bool) -> some View {
    let id = start ? model.from : model.to
    let label = start ? "Откуда" : "Куда"
    return Button {
      model.panel = .search(start)
    } label: {
      HStack(spacing: 12) {
        if let id {
          LineBadge(id: id)
          Text(Network.station(id).label).font(.body.weight(.semibold)).lineLimit(2)
            .minimumScaleFactor(0.82)
        } else {
          Image(systemName: start ? "circle.circle.fill" : "mappin.circle.fill")
            .font(.system(size: 23)).foregroundStyle(start ? Color.accentColor : .red).frame(
              width: 26)
          Text(label).font(.body.weight(.medium)).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
      }.frame(minHeight: 52).contentShape(Rectangle())
    }.accessibilityLabel(label + (id.map { ", " + Network.station($0).label } ?? ""))
  }
}
