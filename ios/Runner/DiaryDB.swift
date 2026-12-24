import Foundation
import SQLite3

/// The platform channel runs these operations serially on a dedicated queue.
final class DiaryDB {
  enum Failure: Error { case archive, database }
  private var db: OpaquePointer?
  private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
  init(at file: URL) throws {
    guard sqlite3_open(file.path, &db) == SQLITE_OK else {
      sqlite3_close(db)
      db = nil
      throw Failure.database
    }
    try execute("PRAGMA secure_delete=ON")
    try execute("CREATE TABLE IF NOT EXISTS diary(day TEXT PRIMARY KEY, payload TEXT NOT NULL)")
    try execute("CREATE TABLE IF NOT EXISTS metadata(name TEXT PRIMARY KEY)")
  }
  deinit { sqlite3_close(db) }
  private func execute(_ sql: String) throws {
    guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw Failure.database }
  }
  private func query(_ sql: String, _ args: [String] = [], _ row: (OpaquePointer) throws -> Void = {_ in}) throws {
    var statement: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw Failure.database }
    defer { sqlite3_finalize(statement) }
    for (i,arg) in args.enumerated() {
      guard sqlite3_bind_text(statement, Int32(i+1), arg, -1, transient) == SQLITE_OK else { throw Failure.database }
    }
    while true {
      switch sqlite3_step(statement) {
      case SQLITE_ROW: try row(statement)
      case SQLITE_DONE: return
      default: throw Failure.database
      }
    }
  }
  private func rows() throws -> [String:String] {
    var result = [String:String]()
    try query("SELECT day,payload FROM diary") { stmt in
      result[String(cString:sqlite3_column_text(stmt,0))] = String(cString:sqlite3_column_text(stmt,1))
    }
    return result
  }
  func load(defaults: UserDefaults = .standard) throws -> String {
    var migrated = false
    try query("SELECT 1 FROM metadata WHERE name='imported'") { _ in migrated = true }
    if !migrated {
      if let legacy = defaults.string(forKey:"moyu.shifts") { try save(legacy) }
      try execute("INSERT INTO metadata VALUES ('imported')")
    }
    let decoded = try rows().mapValues { try JSONSerialization.jsonObject(with: Data($0.utf8)) }
    let data = try JSONSerialization.data(withJSONObject: decoded)
    defaults.removeObject(forKey:"moyu.shifts")
    return String(decoding:data,as:UTF8.self)
  }
  func save(_ raw: String, replaceAll: Bool = true) throws {
    guard let data = try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String:[String:Any]] else { throw Failure.archive }
    try execute("BEGIN IMMEDIATE")
    do {
      var previous = replaceAll ? try rows() : [:]
      for (day, payload) in data {
        guard day.range(of:"^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options:.regularExpression) != nil,
              (payload["schema"] as? Int ?? 1) <= 2 else { throw Failure.archive }
        let text = String(decoding:try JSONSerialization.data(withJSONObject:payload,options:[.sortedKeys]),as:UTF8.self)
        if previous.removeValue(forKey:day) != text {
          try query("INSERT OR REPLACE INTO diary VALUES (?,?)",[day,text])
        }
      }
      for day in previous.keys { try query("DELETE FROM diary WHERE day=?",[day]) }
      try execute("COMMIT")
    } catch { try? execute("ROLLBACK"); throw error }
  }
}
