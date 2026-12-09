import SwiftUI

// MARK: - Haptics

#if canImport(UIKit)
import UIKit

/// Thin wrappers over the feedback generators so a view can answer a finger
/// with one call instead of holding a generator of its own. Compiled out on
/// platforms without UIKit, so previews and the macOS node-driver still build.
enum Haptics {
    /// A light tick, for a tap that changed nothing durable.
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// A firmer tick, for a tap that performed an action.
    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// The subtle tick iOS uses for a changing selection.
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// The pulse that marks a completed action.
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
#else
/// No-op stand-ins for platforms without UIKit.
enum Haptics {
    static func light() {}
    static func medium() {}
    static func selection() {}
    static func success() {}
}
#endif

// MARK: - Clipboard

/// Copies text to the system pasteboard with a confirming haptic. A phone has
/// no Cmd+C, so copy is a first-class touch gesture here.
enum Clipboard {
    @discardableResult
    static func copy(_ text: String, feedback: Bool = true) -> Bool {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        if feedback { Haptics.success() }
        return true
        #else
        return false
        #endif
    }
}

// MARK: - Swipe

/// The four directions a finger swipe can travel.
enum SwipeDirection {
    case up, down, left, right
}

/// Turns a finger drag into a one-shot action once it crosses a distance
/// threshold. `DragGesture` reports every frame, so this fires `action` once
/// per completed swipe and only along the requested axis.
struct SwipeGestureModifier: ViewModifier {
    let direction: SwipeDirection
    let threshold: CGFloat
    let action: () -> Void

    @State private var fired = false

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        guard !fired, matches(value.translation) else { return }
                        fired = true
                        action()
                    }
                    .onEnded { _ in fired = false }
            )
    }

    private func matches(_ translation: CGSize) -> Bool {
        let dx = translation.width
        let dy = translation.height
        switch direction {
        case .left: return dx <= -threshold && abs(dx) > abs(dy)
        case .right: return dx >= threshold && abs(dx) > abs(dy)
        case .up: return dy <= -threshold && abs(dy) > abs(dx)
        case .down: return dy >= threshold && abs(dy) > abs(dx)
        }
    }
}

extension View {
    /// Runs `action` once when a finger travels at least `threshold` points in
    /// `direction`. Drags on the other axis fall through to the views below.
    func onSwipe(_ direction: SwipeDirection,
                 threshold: CGFloat = 60,
                 perform action: @escaping () -> Void) -> some View {
        modifier(SwipeGestureModifier(direction: direction,
                                      threshold: threshold,
                                      action: action))
    }
}
