#if IMOYU_SCREEN_TIME
import SwiftUI
import FamilyControls
import DeviceActivity


@available(iOS 16.0, *)
struct WorkScreen: View {
  let periods: [DateInterval]
  @Environment(\.dismiss) private var dismiss
  @State private var picker = false
  @State private var choice = (try? JSONDecoder().decode(FamilyActivitySelection.self, from: UserDefaults.standard.data(forKey:"moyu.selection") ?? Data())) ?? FamilyActivitySelection()
  @State private var refresh = UUID()
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment:.leading,spacing:16) {
          Text("按所选时段展示 iPhone 用量。柱高表示每小时使用时长，拿起次数仅统计关联应用的拿起。系统可能按整点汇总或延迟更新。").font(.subheadline).foregroundStyle(.secondary)
          Button { picker = true } label: {
            Label(choice.applicationTokens.isEmpty && choice.categoryTokens.isEmpty && choice.webDomainTokens.isEmpty ? "全部应用 · 点此筛选" : "已筛选 · 修改范围", systemImage:"slider.horizontal.3")
          }.buttonStyle(.borderedProminent)
          ForEach(periods,id:\.start) { period in
            VStack(alignment:.leading,spacing:12) {
              Text(period.start.formatted(.dateTime.month().day().hour().minute()) + " — " + period.end.formatted(.dateTime.hour().minute())).font(.headline)
              DeviceActivityReport(.init("MoYu.Work"),filter: DeviceActivityFilter(segment:.hourly(during:period),devices:.init([.iPhone]),applications:choice.applicationTokens,categories:choice.categoryTokens,webDomains:choice.webDomainTokens))
                .frame(height:356)
            }.padding().background(Color(uiColor:.secondarySystemBackground),in:RoundedRectangle(cornerRadius:20))
          }.id(refresh)
          Text("报告仅在此显示，手机使用可能包含工作。不会自动算作摸鱼，也不会写入分享图。").font(.footnote).foregroundStyle(.secondary)
        }.padding(.horizontal,20).padding(.vertical,16)
      }.tint(Color(red:0.03, green:0.48, blue:0.41)).navigationTitle("屏幕使用时间").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement:.cancellationAction) { Button("完成") { dismiss() } }
        ToolbarItem(placement:.primaryAction) { Button("刷新") { refresh=UUID() } }
      }
      .familyActivityPicker(isPresented:$picker,selection:$choice)
      .onChange(of:choice) { value in
        UserDefaults.standard.set(try? JSONEncoder().encode(value),forKey:"moyu.selection")
        refresh=UUID()
      }
    }
  }
}
#endif
import MapKit
import Flutter

@MainActor
enum NativeTools {
 #if IMOYU_SCREEN_TIME
 static func screen(_ call:FlutterMethodCall, _ host:UIViewController?, _ result:@escaping FlutterResult) {
   guard #available(iOS 16.0,*),let host,let ranges=call.arguments as? [[Int64]] else {result("需要 iOS 16 或更高版本");return}
   #if targetEnvironment(simulator)
   result("模拟器没有真实屏幕用量。请在已签名的 iPhone 上授权，或使用手动记录。")
   #else
   let periods=ranges.compactMap { pair -> DateInterval? in
     guard pair.count==2,pair[1]>pair[0] else{return nil}
     return DateInterval(start:Date(timeIntervalSince1970:Double(pair[0])/1000),end:Date(timeIntervalSince1970:Double(pair[1])/1000))
   }
   guard !periods.isEmpty else {result("暂无工作时段");return}
   Task {
     do {
       try await AuthorizationCenter.shared.requestAuthorization(for:.individual)
       guard host.view.window != nil,host.presentedViewController == nil else {result("请回到首页后重试");return}
       let sheet=UIHostingController(rootView:WorkScreen(periods:periods))
       host.present(sheet,animated:true)
       result(nil)
     } catch {result("屏幕使用时间未授权，请检查系统设置和应用签名权限，仍可手动记录。")}
   }
   #endif
 }
 #endif
 static func maps(_ call:FlutterMethodCall,_ result:@escaping FlutterResult) {
   guard let args=call.arguments as? [String:String],let a=args["home"],let b=args["office"],let mode=args["mode"],!a.isEmpty,!b.isEmpty else {result(nil);return}
   Task {
    do {
      func resolve(_ place:String, _ key:String) async throws -> MKMapItem {
        if let lat = Double(args[key+"Lat"] ?? ""), let lon = Double(args[key+"Lon"] ?? "") {
          let point = CLLocationCoordinate2D(latitude: lat, longitude: lon)
          guard CLLocationCoordinate2DIsValid(point) else { throw URLError(.badURL) }
          return MKMapItem(placemark: MKPlacemark(coordinate: point))
        }
        let search=MKLocalSearch.Request()
        search.naturalLanguageQuery=place
        guard let first=try await MKLocalSearch(request:search).start().mapItems.first else {throw URLError(.badURL)}
        return first
      }
      let home=try await resolve(a,"home")
      let office=try await resolve(b,"office")
      func eta(_ from:MKMapItem,_ to:MKMapItem,_ outbound:Bool) async throws -> MKDirections.ETAResponse {
        let req=MKDirections.Request()
        req.source=from
        req.destination=to
        switch mode {
        case "步行": req.transportType = .walking
        case "自行车","电动车":req.transportType = .cycling
        case "公交","地铁","公共交通":req.transportType = .transit
        case "自动":req.transportType = .any
        default:req.transportType = .automobile
        }
        if let milliseconds = Double(args[outbound ? "arrival" : "departure"] ?? "") {
          let planned = Date(timeIntervalSince1970: milliseconds / 1000)
          if planned > Date() {
            if outbound { req.arrivalDate = planned }
            else { req.departureDate = planned }
          }
        }
        return try await MKDirections(request:req).calculateETA()
      }
      let outbound=try await eta(home,office,true)
      let inbound=try await eta(office,home,false)
      guard outbound.distance>0,inbound.distance>0,outbound.expectedTravelTime>0,inbound.expectedTravelTime>0 else {result(nil);return}
      let label:String
      switch outbound.transportType {
      case .walking: label = "步行"
      case .automobile: label = "开车"
      case .transit: label = "公共交通"
      case .cycling: label = "自行车"
      default: label = "自动"
      }
      result(["mode":outbound.transportType == inbound.transportType ? label : "自动","km":outbound.distance/1000,"backKm":inbound.distance/1000,"go":Int(ceil(outbound.expectedTravelTime/60)),"back":Int(ceil(inbound.expectedTravelTime/60))] as [String:Any])
    } catch {result(nil)}
   }
 }
}
