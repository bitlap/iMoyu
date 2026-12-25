import Flutter
import MapKit
import SwiftUI

private struct Place: Identifiable {
  let id: Int
  let item: MKMapItem
  var coordinate: CLLocationCoordinate2D { item.placemark.coordinate }
  var name: String { item.name ?? item.placemark.title ?? "地图地点" }
  var address: String { item.placemark.title ?? "" }
  var payload: [String: Any] {
    ["name": name, "address": address, "lat": coordinate.latitude, "lon": coordinate.longitude]
  }
}

struct PlacePicker: View {
  let title: String
  let city: String
  let finish: ([String: Any]?) -> Void
  @State private var query = ""
  @State private var local = true
  @State private var results: [Place] = []
  @State private var region = MKCoordinateRegion()
  @State private var message = ""
  @State private var retry = 0
  @FocusState private var focused: Bool
  private let jade = Color(red: 0.03, green: 0.50, blue: 0.44)
  private var keyword: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var searchText: String {
    local && !city.isEmpty && !keyword.hasPrefix(city) ? city + " " + keyword : keyword
  }

  @MainActor static func present(_ host: UIViewController?, _ arguments: Any?, _ result: @escaping FlutterResult) {
    guard let host, host.presentedViewController == nil, let args = arguments as? [String: String] else {
      result(FlutterError(code: "busy", message: nil, details: nil))
      return
    }
    var completed = false
    let picker = PlacePicker(title: args["title"] ?? "选择地点", city: args["city"] ?? "") { [weak host] value in
      guard !completed else { return }
      completed = true
      host?.dismiss(animated: true) { result(value) }
    }
    let screen = UIHostingController(rootView: picker)
    screen.modalPresentationStyle = .fullScreen
    host.present(screen, animated: true)
  }

  var body: some View {
    NavigationView {
      VStack(spacing: 12) {
        HStack {
          if !city.isEmpty {
            Button(local ? city : "不限城市") { local.toggle() }
              .lineLimit(1).frame(maxWidth: 100)
            Divider().frame(height: 18)
          }
          Image(systemName: "magnifyingglass").foregroundColor(.secondary)
          TextField("搜索小区、公司或地标", text: $query)
            .focused($focused).submitLabel(.search).onSubmit { focused = false }
          if !query.isEmpty {
            Button { query = ""; focused = true } label: {
              Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
            }.accessibilityLabel("清空")
          }
        }.padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
          .padding(.horizontal)
        if results.isEmpty {
          Spacer()
          if keyword.isEmpty {
            Image(systemName: "map.fill").font(.largeTitle).foregroundColor(jade)
            Text("选附近的地标即可，无需门牌号")
            Text("关键词和所选城市会发送给 Apple 地图").font(.footnote).foregroundColor(.secondary)
          } else if message.isEmpty {
            ProgressView("正在搜索")
          } else {
            Text(message).foregroundColor(.secondary)
            Button("重新搜索") { retry += 1 }
          }
          Spacer()
        } else {
          Map(coordinateRegion: $region, annotationItems: results) { place in
            MapAnnotation(coordinate: place.coordinate) {
              Button { finish(place.payload) } label: { marker(place.id) }.accessibilityLabel(place.name)
            }
          }.frame(height: focused ? 100 : 190)
          List(results) { place in
            Button { finish(place.payload) } label: {
              HStack(spacing: 12) {
                marker(place.id)
                VStack(alignment: .leading, spacing: 4) {
                  Text(place.name).foregroundColor(.primary)
                  if !place.address.isEmpty {
                    Text(place.address).font(.footnote).foregroundColor(.secondary)
                  }
                }
              }.padding(.vertical, 5)
            }
          }.listStyle(.plain)
        }
      }
      .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { finish(nil) } } }
      .onAppear { focused = true }
      .task(id: [searchText, String(retry)]) { await search() }
    }.navigationViewStyle(.stack).tint(jade)
  }

  private func marker(_ number: Int) -> some View {
    Text(String(number)).font(.caption.bold()).foregroundColor(.white)
      .frame(width: 28, height: 28).background(jade, in: Circle()).overlay(Circle().stroke(.white, lineWidth: 2))
  }

  @MainActor private func search() async {
    results = []
    message = ""
    guard !keyword.isEmpty else { return }
    let request = MKLocalSearch.Request()
    request.naturalLanguageQuery = searchText
    do {
      try await Task.sleep(nanoseconds: 400_000_000)
      let response = try await MKLocalSearch(request: request).start()
      try Task.checkCancellation()
      let items = response.mapItems.filter { CLLocationCoordinate2DIsValid($0.placemark.coordinate) }
      guard !items.isEmpty else { throw MKError(.placemarkNotFound) }
      region = response.boundingRegion
      region.span.latitudeDelta = max(0.008, region.span.latitudeDelta)
      region.span.longitudeDelta = max(0.008, region.span.longitudeDelta)
      results = items.enumerated().map { Place(id: $0.offset + 1, item: $0.element) }
    } catch {
      guard !Task.isCancelled else { return }
      message = (error as? MKError)?.code == .placemarkNotFound
        ? "没找到地点，试试附近地标或更换城市范围" : "地图暂时不可用，请检查网络"
    }
  }
}
