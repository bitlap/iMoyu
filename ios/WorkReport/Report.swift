import DeviceActivity
import ExtensionKit
import SwiftUI

struct Usage {
  var seconds: Double = 0
  var pickups = 0
  var notifications = 0
  var apps: [String:Double] = [:]
  var hours: [Date:Double] = [:]
}

struct ReportCard: View {
  let data: Usage
  private let jade = Color(red:0.03, green:0.48, blue:0.41)
  func duration(_ n: Double) -> String { n == 0 ? "0 分钟" : n < 60 ? "不足 1 分钟" : "\(Int(n)/60) 分钟" }
  func metric(_ name:String,_ value:String) -> some View {
    VStack(alignment:.leading,spacing:5){
      Text(name).font(.caption).foregroundStyle(.secondary)
      Text(value).font(.headline.monospacedDigit()).foregroundStyle(jade).minimumScaleFactor(0.7).lineLimit(1)
    }.frame(maxWidth:.infinity,alignment:.leading)
  }
  var body: some View {
    VStack(alignment:.leading,spacing:14) {
      if data.hours.isEmpty {
        Text("暂无可用数据，请稍后刷新或调整筛选。").foregroundStyle(.secondary)
      } else {
        HStack {
          metric("使用时长", duration(data.seconds))
          metric("应用拿起","\(data.pickups) 次")
          metric("应用通知","\(data.notifications) 条")
        }
        let hours=data.hours.keys.sorted()
        HStack(alignment:.bottom,spacing:4) {
          ForEach(hours,id:\.self){ stamp in
            let seconds=data.hours[stamp] ?? 0
            VStack(spacing:4){
              RoundedRectangle(cornerRadius:4).fill(jade.opacity(0.75)).frame(height:max(3, min(1,seconds/3600)*56))
              if hours.count <= 8 {Text(stamp.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)))).font(.caption2).foregroundStyle(.secondary)}
            }
          }
        }.frame(height:76,alignment:.bottom)
        Divider()
        ForEach(data.apps.keys.sorted {data.apps[$0]! > data.apps[$1]!}.prefix(4),id:\.self) { name in
          HStack { Text(name).lineLimit(1); Spacer(); Text(duration(data.apps[name]!)).monospacedDigit().foregroundStyle(.secondary) }.font(.subheadline)
        }
      }
      Spacer(minLength:0)
    }.frame(maxWidth:.infinity,alignment:.leading)
  }
}

struct Summary: DeviceActivityReportScene {
  let context = DeviceActivityReport.Context("MoYu.Work")
  let content: (Usage) -> ReportCard
  func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> Usage {
    var result = Usage()
    for await device in data {
      for await segment in device.activitySegments {
        result.seconds += segment.totalActivityDuration
        result.hours[segment.dateInterval.start, default:0] += segment.totalActivityDuration
        for await category in segment.categories {
          for await app in category.applications {
            result.pickups += app.numberOfPickups
            result.notifications += app.numberOfNotifications
            let name = app.application.localizedDisplayName ?? "未命名应用"
            result.apps[name,default: 0] += app.totalActivityDuration
          }
        }
      }
    }
    return result
  }
}
@main
struct WorkReport: DeviceActivityReportExtension {
  var body: some DeviceActivityReportScene { Summary { ReportCard(data:$0) } }
}
