import Foundation

@main struct TestDiary {
  static func main() throws {
    let id = "moyuyu-test-"+UUID().uuidString
    let file=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent(id)
    let defaults=UserDefaults(suiteName:id)!
    defer { defaults.removePersistentDomain(forName:id); try? FileManager.default.removeItem(at:file) }
    defaults.set("bad JSON",forKey:"moyu.shifts")
    let db=try DiaryDB(at:file)
    do { _ = try db.load(defaults:defaults); fatalError("corruption accepted") } catch {}
    precondition(defaults.string(forKey:"moyu.shifts") != nil)
    defaults.set(#"{"2026-12-20":{"items":[0,1],"city":"上海市"}}"#,forKey:"moyu.shifts")
    let migrated=try db.load(defaults:defaults)
    precondition(migrated.contains("上海市") && defaults.string(forKey:"moyu.shifts")==nil)
    try db.save(#"{"2026-12-20":{"schema":2,"snapshot":{"score":23}},"2026-12-21":{"mood":"开心"}}"#)
    try db.save(#"{"2026-12-21":{"mood":"开心","schema":2}}"#,replaceAll:false)
    let reopened=try DiaryDB(at:file)
    let saved=try reopened.load(defaults:defaults)
    precondition(saved.contains("开心") && saved.contains("23"))
    do { try db.save(#"{"2026-12-20":{"schema":9}}"#);fatalError("unknown version") }catch {}
    let after=try db.load(defaults:defaults)
    precondition(after.contains("开心") && after.contains("23"))
    try db.save(#"{"2026-12-20":{"schema":2}}"#)
    let removed=try db.load(defaults:defaults)
    precondition(!removed.contains("开心"))
    try db.save("{}")
    let empty=try db.load(defaults:defaults)
    precondition(empty=="{}")
    print("SQLite migration, rollback, reopening, delete and clear passed")
  }
}
