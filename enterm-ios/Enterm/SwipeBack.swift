import SwiftUI
import UIKit

/// The iPhone's own way back: a pull from the left edge. The page follows the finger and goes when it is let go
/// far enough or fast enough. It works over the terminal too, which has scrolling of its own.
struct SwipeBack: ViewModifier {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shift: CGFloat = 0
    @State private var leaving = false

    func body(content: Content) -> some View {
        GeometryReader { page in
            content
                .offset(x: reduce ? 0 : shift)
                .opacity(leaving ? 0 : 1)
                .background(EdgePull(enabled: model.canGoBack && !leaving) { pull in
                    switch pull {
                    case .moved(let distance):
                        shift = max(0, distance)
                    case .ended(let distance, let speed):
                        if distance > page.size.width * 0.35 || (speed > 600 && distance > 24) { leave(page.size.width) } else { settle() }
                    case .cancelled:
                        settle()
                    }
                })
        }
    }

    private func settle() {
        withAnimation(.easeOut(duration: 0.2)) { shift = 0 }
    }

    private func leave(_ width: CGFloat) {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        guard !reduce else {
            shift = 0
            model.goBack()
            return
        }
        withAnimation(.easeOut(duration: 0.16)) { shift = width } completion: {
            // The page under it comes in from a little to the left, as if it had been there all along.
            leaving = true
            shift = -width * 0.18
            model.goBack()
            withAnimation(.easeOut(duration: 0.18)) {
                leaving = false
                shift = 0
            }
        }
    }
}

extension View {
    func swipeBack() -> some View { modifier(SwipeBack()) }
}

/// UIKit's edge recognizer on the window's own view, so that it is asked before any scrolling under it.
private struct EdgePull: UIViewRepresentable {
    enum Pull {
        case moved(CGFloat)
        case ended(CGFloat, speed: CGFloat)
        case cancelled
    }
    let enabled: Bool
    let onPull: (Pull) -> Void

    func makeUIView(context: Context) -> Host { Host() }
    func updateUIView(_ view: Host, context: Context) {
        view.onPull = onPull
        view.pull.isEnabled = enabled
    }
    static func dismantleUIView(_ view: Host, coordinator: ()) { view.pull.view?.removeGestureRecognizer(view.pull) }

    final class Host: UIView, UIGestureRecognizerDelegate {
        var onPull: ((Pull) -> Void)?
        lazy var pull: UIScreenEdgePanGestureRecognizer = {
            let pull = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(pulled))
            pull.edges = .left
            pull.delegate = self
            return pull
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            pull.view?.removeGestureRecognizer(pull)
            window?.rootViewController?.view.addGestureRecognizer(pull)
        }

        @objc private func pulled() {
            let distance = pull.translation(in: pull.view).x
            switch pull.state {
            case .began, .changed: onPull?(.moved(distance))
            case .ended: onPull?(.ended(distance, speed: pull.velocity(in: pull.view).x))
            case .cancelled, .failed: onPull?(.cancelled)
            default: break
            }
        }

        /// Scrolling and the terminal's text selection wait until it is clear this is not a pull from the edge.
        /// A touch anywhere else fails this one at once, so nothing else gets slower.
        func gestureRecognizer(_ own: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer || other is UILongPressGestureRecognizer
        }
    }
}
