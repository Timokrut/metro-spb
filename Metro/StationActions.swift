import SwiftUI

/// A thumb-reachable replacement for the route controls during a long press.
struct StationActions: View {
  @Environment(MetroModel.self) private var model
  let id: Int
  let dismiss: () -> Void

  var body: some View {
    let station = Network.station(id)
    let saved = model.stars.contains(id)
    VStack(spacing: 8) {
      HStack(spacing: 8) {
        LineBadge(id: id)
        Text(station.label).font(.headline).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        Button {
          model.action(id, .favorite)
        } label: {
          Image(systemName: saved ? "star.fill" : "star")
            .foregroundStyle(saved ? Color.orange : .primary)
            .frame(width: 44, height: 44)
        }.accessibilityLabel(saved ? "Из избранного" : "В избранное")
        Button(action: dismiss) {
          Image(systemName: "xmark.circle.fill").font(.title2)
            .foregroundStyle(.secondary).frame(width: 44, height: 44)
        }.accessibilityLabel("Закрыть быстрые действия")
      }
      HStack(spacing: 8) {
        if !model.table.closed.contains(id) {
          action("Отсюда", .from)
          action("Сюда", .to)
          Button {
            choose(.details)
          } label: {
            Image(systemName: "clock").font(.title3).frame(width: 48, height: 48)
              .background(Color(uiColor: .secondarySystemFill), in: Circle())
          }.accessibilityLabel("Расписание")
        } else {
          action("Станция закрыта · Подробнее", .details)
        }
      }
    }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
      .floating(radius: 30)
      .accessibilityAction(.escape, dismiss)
  }

  private func action(_ title: String, _ selection: Selection) -> some View {
    Button {
      choose(selection)
    } label: {
      Text(title).font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
        .foregroundStyle(selection == .from ? Color.accentColor : .white)
        .background(Color.accentColor.opacity(selection == .from ? 0.12 : 1), in: Capsule())
    }
  }

  private func choose(_ selection: Selection) {
    dismiss()
    model.action(id, selection)
  }
}
