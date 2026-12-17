import SwiftUI

struct StationPreview: View {
  let station: Station
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        LineBadge(id: station.id)
        Text(station.label).font(.title2.bold()).minimumScaleFactor(0.75)
      }
      Text(Network.names[station.line]).font(.subheadline).foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal)
  }
}

struct StationView: View {
  @Environment(MetroModel.self) var model
  let id: Int
  var body: some View {
    let saved = model.stars.contains(id)
    let stop = Network.station(id)
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        HStack {
          StationPreview(station: stop)
          Button {
            model.action(id, .favorite)
          } label: {
            Image(systemName: saved ? "star.fill" : "star").font(.title2).foregroundStyle(.orange)
              .frame(width: 44, height: 44)
          }.accessibilityLabel(saved ? "Из избранного" : "В избранное")
        }
        HStack {
          Button {
            model.action(id, .from)
          } label: {
            Label("Отсюда", systemImage: "location.circle").frame(maxWidth: .infinity)
          }.buttonStyle(.bordered)
          Button {
            model.action(id, .to)
          } label: {
            Label("Сюда", systemImage: "mappin.circle").frame(maxWidth: .infinity)
          }.buttonStyle(.borderedProminent)
        }.controlSize(.large).fontWeight(.semibold)
        ScheduleView(id: id)
        if !Network.connections(id).isEmpty {
          Text("Переходы").font(.headline)
          ForEach(Network.connections(id), id: \.self) { next in
            NavigationLink(value: next) {
              HStack {
                LineBadge(id: next)
                Text(Network.station(next).label)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote)
              }
            }
          }
        }
      }.padding(.horizontal, 20).padding(.bottom, 40)
    }.navigationTitle("Станция").navigationBarTitleDisplayMode(.inline)
  }
}

enum Links {
  static let timetable = URL(string: "https://metro.spb.ru/rejimrabotystancii.html")!
  static let repairs = URL(string: "https://metro.spb.ru/remeskltr.html")!
}

struct AboutView: View {
  var body: some View {
    List {
      Section {
        HStack(spacing: 14) {
          Image("Mark").resizable().frame(width: 55, height: 55).clipShape(
            RoundedRectangle(cornerRadius: 13))
          VStack(alignment: .leading) {
            Text("Metro").font(.title2.bold())
            Text("Петербург · 6 линий").foregroundStyle(.secondary)
          }
        }
        Label(
          "Нажмите на станцию, чтобы открыть расписание. Удерживайте для быстрых действий.",
          systemImage: "hand.tap")
        Label(
          "Дважды коснитесь схемы, чтобы увеличить её. Кнопка со стрелками покажет всю сеть.",
          systemImage: "arrow.up.left.and.arrow.down.right")
      }
      Section("Петербургский метрополитен") {
        Link("Официальное расписание", destination: Links.timetable)
        Link("Ремонты и ограничения входа", destination: Links.repairs)
        Link("Справочная · 8 800 350-11-55", destination: URL(string: "tel:88003501155")!)
      }
      Section("О расчёте") {
        Text(
          "Время в пути приблизительное. Маршруты строятся по схеме без учёта времени суток, ремонтов и задержек. Перед поздней поездкой проверьте все пересадки."
        )
      }
    }.navigationTitle("О приложении").navigationBarTitleDisplayMode(.inline)
  }
}
