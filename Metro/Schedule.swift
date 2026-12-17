import SwiftUI

struct ScheduleView: View {
  let id: Int
  var body: some View {
    Link("Официальное расписание", destination: Links.timetable)
  }
}
