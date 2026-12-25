#if !WIDGET_EXT
import SwiftUI
import UIKit

/// Касание мимо поля закрывает клавиатуру — во всём приложении, на любом экране и листе.
/// Жест висит на окне, касания не перехватывает: кнопки, списки и прокрутка работают как раньше.
/// Касания по самим полям ввода он пропускает, чтобы можно было переставить курсор или перейти в другое поле.
final class KeyboardDismissTap: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardDismissTap()
    private static let name = "embera.dismissKeyboard"

    func install(on view: UIView) {
        if view.gestureRecognizers?.contains(where: { $0.name == Self.name }) == true { return }
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.name = Self.name
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        g.view?.endEditing(true)
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var v = touch.view
        while let x = v {
            if x is UITextField || x is UITextView || x is UISearchBar { return false }
            v = x.superview
        }
        return true
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

/// Ставит жест на окно, в котором оказался экран.
private struct KeyboardDismissInstaller: UIViewRepresentable {
    final class Probe: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let w = window { KeyboardDismissTap.shared.install(on: w) }
        }
    }
    func makeUIView(context: Context) -> Probe {
        let v = Probe(); v.isUserInteractionEnabled = false; v.backgroundColor = .clear; return v
    }
    func updateUIView(_ uiView: Probe, context: Context) {}
}

extension View {
    /// Закрывать клавиатуру касанием мимо поля (ставится один раз у корня окна).
    func dismissKeyboardOnTapOutside() -> some View {
        background(KeyboardDismissInstaller().frame(width: 0, height: 0).accessibilityHidden(true))
    }
}
#endif
