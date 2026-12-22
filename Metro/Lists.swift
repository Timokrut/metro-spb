import SwiftUI

struct StationList: View {
  @Environment(MetroModel.self) var model
  let start: Bool?
  @State private var query = ""
  @State private var line = 0
  var body: some View {
    let results = Network.stations.filter { (line == 0 || line == $0.line) && $0.matches(query) }
      .sorted { $0.label.localizedCompare($1.label) == .orderedAscending }
    List {
      if start != nil || !query.isEmpty {
        Section {
          HStack {
            ForEach(0...6, id: \.self) { index in
              Button {
                line = index
              } label: {
                if index == 0 {
                  Text("Все").font(.footnote.bold()).frame(height: 30)
                } else {
                  LineBadge(id: index * 100)
                }
              }.buttonStyle(.plain)
                .padding(2).overlay {
                  if line == index { Capsule().stroke(Color.primary, lineWidth: 2) }
                }
              if index < 6 { Spacer(minLength: 0) }
            }
          }
        }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
      }
      if query.isEmpty && line == 0 {
        if start == nil && !model.routes.items.isEmpty {
          Section("Маршруты") {
            ForEach(model.routes.items) { item in SavedRouteRow(item: item) }
          }
        }
        if !model.stars.isEmpty {
          Section(start == nil ? "Станции" : "Избранное") { rows(model.stars.sorted()) }
        } else if start == nil && model.routes.items.isEmpty {
          ContentUnavailableView(
            "Пока нет избранного", systemImage: "star",
            description: Text("Нажмите на звезду в карточке станции или рядом с готовым маршрутом.")
          )
        }
        if !model.recent.isEmpty { Section("Недавние") { rows(model.recent) } }
      }
      if start != nil || !query.isEmpty {
        Section(line == 0 ? "Все станции" : Network.names[line]) { rows(results.map(\.id)) }
        if results.isEmpty { ContentUnavailableView.search(text: query) }
      }
    }
    .navigationTitle(start.map { $0 ? "Откуда" : "Куда" } ?? "Избранное")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(
      text: $query, placement: .navigationBarDrawer(displayMode: .always),
      prompt: "Станция или вокзал"
    )
    .scrollDismissesKeyboard(.immediately)
    .onChange(of: query) { _, q in if q.isEmpty && start == nil { line = 0 } }
  }
  func rows(_ ids: [Int]) -> some View {
    ForEach(ids, id: \.self) { id in
      let s = Network.station(id)
      let star = model.stars.contains(id)
      HStack {
        Button {
          if let start { model.action(id, start ? .from : .to) } else { model.action(id, .details) }
        } label: {
          HStack(spacing: 12) {
            LineBadge(id: id)
            if model.table.closed.contains(id) {
              Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).accessibilityLabel(
                "Закрыта")
            }
            Text(s.label).foregroundStyle(.primary).multilineTextAlignment(.leading)
            Spacer()
          }.frame(minHeight: 36).contentShape(Rectangle())
        }.buttonStyle(.plain)
        if start != nil {
          Button {
            model.action(id, .details)
          } label: {
            Image(systemName: "info.circle").frame(width: 34, height: 36)
          }.buttonStyle(.borderless).accessibilityLabel("Расписание станции " + s.label)
        } else {
          Button {
            model.action(id, .favorite)
          } label: {
            Image(systemName: star ? "star.fill" : "star").foregroundStyle(
              star ? Color.orange : Color.secondary
            ).frame(width: 34, height: 36)
          }.buttonStyle(.borderless).accessibilityLabel(star ? "Из избранного" : "В избранное")
        }
      }.swipeActions {
        Button {
          model.action(id, .favorite)
        } label: {
          Label(star ? "Убрать" : "Сохранить", systemImage: star ? "star.slash" : "star")
        }.tint(.orange)
      }
    }
  }
}

struct RouteView: View {
  @Environment(MetroModel.self) var model
  var body: some View {
    if let trip = model.trip {
      List {
        Section {
          HStack {
            VStack(alignment: .leading, spacing: 4) {
              Text("≈ \(trip.minutes) мин").font(.title.bold())
              Text(trip.changeText).foregroundStyle(.secondary)
            }
            Spacer()
            RouteStar(trip: trip)
            ShareLink(item: trip.summary) { Image(systemName: "square.and.arrow.up").font(.title3) }
              .buttonStyle(.borderless)
          }
          if trip.waitingMinutes > 0 {
            Label(trip.waitingText, systemImage: "clock")
              .font(.subheadline).foregroundStyle(.secondary)
          }
          if let other = model.alternative {
            Button {
              model.switchTrip()
            } label: {
              Text(
                "\(other.changes < trip.changes ? "Меньше пересадок" : "Быстрее") · \(other.minutes) мин"
              )
            }
          }
        } footer: {
          Text(
            trip.changes > 0
              ? "Переходы учтены и открыты до 00:15. Спуск и подъём в расчёт не входят."
              : "Спуск и подъём в расчёт не входят.")
        }
        ForEach(trip.legs) { leg in
          Section {
            if leg.walking {
              Label("Перейдите на «\(Network.station(leg.end).label)»", systemImage: "figure.walk")
                .font(.headline)
            } else {
              NavigationLink(value: leg.start) { station(leg.start) }
              if let last = model.table.entries[leg.start]?.trains.first(where: {
                $0.toward == leg.toward.id
              }) {
                LabeledContent("Последний поезд", value: last.last).font(.subheadline)
                  .monospacedDigit()
              }
              let stops = leg.stops.dropFirst().dropLast().filter {
                !model.table.closed.contains($0)
              }
              if !stops.isEmpty {
                DisclosureGroup("По пути · \(stops.count)") {
                  ForEach(stops, id: \.self) { id in
                    NavigationLink(Network.station(id).label, value: id)
                  }
                }.font(.subheadline)
              }
              NavigationLink(value: leg.end) { station(leg.end) }
            }
          } header: {
            HStack {
              Text(leg.walking ? "Переход" : "К станции «\(leg.toward.label)»")
              Spacer()
              Text("\(leg.minutes) мин").fixedSize()
            }
          }
        }
      }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle("Маршрут")
        .navigationBarTitleDisplayMode(.inline)
    }
  }
  func station(_ id: Int) -> some View {
    HStack {
      LineBadge(id: id)
      Text(Network.station(id).label).font(.headline)
    }
  }
}
