import WidgetKit
import SwiftUI
import AppIntents

struct Stamp: TimelineEntry { let date: Date }
struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Stamp { Stamp(date: .now) }
  func getSnapshot(in context: Context, completion: @escaping (Stamp) -> Void) { completion(placeholder(in: context)) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Stamp>) -> Void) {
    completion(Timeline(entries: [placeholder(in: context)], policy: .never))
  }
}
@main
struct PunchWidgets: WidgetBundle {
  var body: some Widget {
    PunchWidget()
    ArrivalWidget()
    DepartureWidget()
  }
}

struct ArrivalWidget: Widget {
  var body: some WidgetConfiguration { SinglePunch(arrival: true).body }
}

struct DepartureWidget: Widget {
  var body: some WidgetConfiguration { SinglePunch(arrival: false).body }
}

private struct SinglePunch {
  let arrival: Bool
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: arrival ? "PunchIn" : "PunchOut", provider: Provider()) { _ in
      Group {
        if arrival {
          Button(intent: CheckInIntent()) { label }
        } else {
          Button(intent: CheckOutIntent()) { label }
        }
      }.buttonStyle(.plain).containerBackground(for: .widget) { Color.clear }
    }
    .configurationDisplayName(arrival ? "上班打卡" : "下班打卡")
    .description("解锁打开摸鱼鱼，记录打卡时间。")
    .supportedFamilies([.accessoryCircular])
  }
  private var label: some View {
    VStack(spacing: 1) {
      Image(systemName: arrival ? "sun.max.fill" : "moon.fill")
      Text(arrival ? "上班" : "下班").font(.caption2.bold())
    }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Circle())
  }
}

struct PunchWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PunchWidget", provider: Provider()) { _ in
      HStack(spacing: 6) {
        Button(intent: CheckInIntent()) { Label("上班", systemImage: "sun.max.fill").frame(maxWidth: .infinity,minHeight: 40) }
        Button(intent: CheckOutIntent()) { Label("下班", systemImage: "moon.fill").frame(maxWidth: .infinity,minHeight: 40) }
      }.font(.caption.bold()).buttonStyle(.plain).containerBackground(for: .widget) { Color.clear }
    }.configurationDisplayName("摸鱼鱼打卡").description("解锁打开摸鱼鱼，记录上班或下班时间。").supportedFamilies([.accessoryRectangular])
  }
}
