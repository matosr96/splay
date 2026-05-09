import AppKit

/// Reflects the number of active jobs as a dock-tile badge.
@MainActor
enum DockProgress {
    static func update(activeCount: Int) {
        NSApp.dockTile.badgeLabel = activeCount > 0 ? "\(activeCount)" : nil
    }

    static func clear() {
        NSApp.dockTile.badgeLabel = nil
    }
}
