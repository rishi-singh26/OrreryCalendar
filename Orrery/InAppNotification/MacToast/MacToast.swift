//
//  MacToast.swift
//  Orrery
//
//  What one notification window shows: a `Codable` copy of an `InAppNotification`, as
//  `ToastWindow` needs for its value. The copy also keeps the content on screen while the
//  window fades out, after the notification has left the queue.
//

#if os(macOS)
import Foundation

struct MacToast: Identifiable, Codable, Hashable {
    /// The id of the notification in `InAppNotificationManager`'s queue.
    let id: UUID
    let type: NotificationType
    let symbol: String?
    let title: String
    let subtitle: String?
    /// The action's closure can't be encoded, so it stays in the queue entry.
    let actionTitle: String?
    /// `nil` for one that stays until it's closed.
    let dismissDuration: Double?
    
    init(_ notification: InAppNotification) {
        id = notification.id
        type = notification.type
        actionTitle = notification.action?.title
        dismissDuration = notification.autoDismiss ? Double(notification.timing.rawValue) : nil
        
        let typeSymbol = notification.type == .neutral ? nil : notification.type.icon
        switch notification.mode {
        case .notification:
            symbol = typeSymbol
            // A notification may have only a message, which then takes the title's place.
            title = notification.title ?? notification.message ?? ""
            subtitle = notification.title == nil ? nil : notification.message
        case .toast:
            // macOS has no toast design: it shows as a notification.
            symbol = typeSymbol
            title = notification.message ?? ""
            subtitle = nil
        case .actionToast:
            symbol = notification.systemImage
            title = notification.title ?? ""
            subtitle = notification.message
        }
    }
}
#endif
