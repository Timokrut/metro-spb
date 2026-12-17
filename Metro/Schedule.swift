import SwiftUI

struct ScheduleView: View {
  @Environment(MetroModel.self) var model
  let id: Int
  var body: some View {
    if let hours = model.table.entries[id] {
      if hours.closed {
        Label(
          "Станция закрыта на реконструкцию. Поезда проходят без остановки.",
          systemImage: "exclamationmark.triangle.fill"
        )
        .foregroundStyle(.orange)
      } else {
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Text("Последние поезда").font(.headline)
            Spacer()
            Text("МСК").font(.caption.weight(.medium)).foregroundStyle(.secondary)
          }
          ForEach(hours.trains) { train in
            HStack {
              Image(systemName: "arrow.right").foregroundStyle(
                Color(uiColor: Palette.lines[id / 100]))
              Text(Network.station(train.toward).label)
              Spacer()
              Text(train.last).font(.title3.bold()).monospacedDigit()
            }
          }
        }.padding(16).background(
          Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
        ForEach(Array(hours.halls.enumerated()), id: \.element.id) { i, hall in
          VStack(alignment: .leading, spacing: 10) {
            HStack {
              Text(hours.halls.count == 1 ? "Вестибюль" : "Вестибюль \(i+1)").font(.headline)
              Spacer()
              TimelineView(.periodic(from: .now, by: 60)) { context in
                if let open = hall.isOpen(at: context.date) {
                  Label(open ? "Вход открыт" : "Вход закрыт", systemImage: "circle.fill")
                    .font(.caption.weight(.medium)).foregroundStyle(
                      open ? Color.green : Color.secondary)
                }
              }
            }
            if !hall.title.isEmpty {
              Text(hall.title).font(.subheadline).foregroundStyle(.secondary)
            }
            if let note = hall.comment { Text(note).font(.footnote).foregroundStyle(.orange) }
            if hall.odd == hall.even {
              time("Открытие", hall.odd)
            } else {
              time("Открытие по нечётным", hall.odd)
              time("Открытие по чётным", hall.even)
            }
            time("Вход до", hall.entrance)
            time("Выход до", hall.exit)
          }
          Divider()
        }
        DisclosureGroup("Первые поезда") {
          VStack(alignment: .leading, spacing: 10) {
            ForEach(hours.trains) { train in
              Text("→ " + Network.station(train.toward).label).font(.subheadline.bold())
              if train.odd == train.even {
                time("Ежедневно", train.odd)
              } else {
                time("По нечётным", train.odd)
                time("По чётным", train.even)
              }
            }
          }.padding(.top, 8)
        }
      }
      VStack(alignment: .leading, spacing: 6) {
        Text(
          "График проверен \(model.table.date.formatted(.dateTime.day().month().year().locale(Locale(identifier:"ru_RU")))). В праздники и при ремонтах возможны изменения."
        )
        Link("Ограничения на сайте метро", destination: Links.repairs)
      }.font(.footnote).foregroundStyle(.secondary)
    } else {
      Link("Расписание на сайте метро", destination: Timetable.source)
    }
  }
  func time(_ name: String, _ value: String) -> some View {
    HStack {
      Text(name).foregroundStyle(.secondary)
      Spacer()
      Text(value).fontWeight(.medium).monospacedDigit()
    }
  }
}
