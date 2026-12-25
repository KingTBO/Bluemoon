import ManagedSettings
import UserNotifications

/// What the two buttons on 轻伴's shield page do (ShieldConfigurationExtension.swift; Tengbo, 2026-12-20: "应该设置为前往轻伴",
/// and the button below "改成我再等等"). Apple lets a shield's buttons only close the app, wait or do nothing: no button can
/// open another app. So 前往轻伴 closes the takeout app and leaves one quiet notification from 轻伴, "点这里回到轻伴", whose
/// tap opens 轻伴 at Today, where she can end the fast if she wants to eat. 我再等等 only closes the app. Nothing here ever
/// lifts the shield: only ending the fast in 轻伴 does (always free). Without notification permission 前往轻伴 just closes.
final class ShieldActionExtension: ShieldActionDelegate {
  override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
    Self.answer(action, completionHandler)
  }

  override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
    Self.answer(action, completionHandler)
  }

  override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
    Self.answer(action, completionHandler)
  }

  static let noteId = "qingban.takeout.back"

  static func answer(_ action: ShieldAction, _ done: @escaping (ShieldActionResponse) -> Void) {
    guard action == .primaryButtonPressed else { done(.close); return }
    let c = UNMutableNotificationContent()
    c.title = "轻伴"
    // since 0.280.0 the tap leads to her minutes when she has some, so the words no longer say "end the fast first"
    // (this extension has no App Group and cannot know how many are left; the shield page says it)
    c.body = "点这里回到轻伴。"
    c.threadIdentifier = noteId
    // one at a time: a second tap replaces the first instead of stacking
    let center = UNUserNotificationCenter.current()
    center.removeDeliveredNotifications(withIdentifiers: [noteId])
    center.add(UNNotificationRequest(identifier: noteId, content: c, trigger: nil)) { _ in
      DispatchQueue.main.async { done(.close) }
    }
  }
}
