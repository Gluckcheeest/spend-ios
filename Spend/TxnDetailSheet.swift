import SwiftUI

// Операция открывается листом из стекла по высоте содержимого: всё помещается сразу,
// сквозь стекло виден экран, откуда её открыли. Потянуть вверх — лист раскроется на весь экран.

struct TxnRef: Identifiable, Hashable { let id: UUID }

private struct OpenTxnKey: EnvironmentKey { static let defaultValue: ((UUID) -> Void)? = nil }
extension EnvironmentValues {
    /// Открыть операцию листом. Есть там, где стоит `txnDetailHost()`.
    var openTxn: ((UUID) -> Void)? {
        get { self[OpenTxnKey.self] }
        set { self[OpenTxnKey.self] = newValue }
    }
}

private struct TxnDetailHost: ViewModifier {
    @State private var shown: TxnRef?
    @Environment(SpendStore.self) private var store: SpendStore?

    func body(content: Content) -> some View {
        content
            .environment(\.openTxn) { id in shown = TxnRef(id: id) }
            .sheet(item: $shown) { r in
                if let store { TxnDetailSheet(id: r.id) { shown = nil }.environment(store).environment(\.hideAmounts, store.hide) }
            }
    }
}

extension View {
    /// Здесь операции из списков открываются своим листом, а не переходом внутрь стека.
    func txnDetailHost() -> some View { modifier(TxnDetailHost()) }
}

/// Строка-ссылка на операцию: лист, если рядом есть `txnDetailHost()`, иначе обычный переход.
struct TxnLink<Label: View>: View {
    let id: UUID
    @ViewBuilder var label: Label
    @Environment(\.openTxn) private var open

    var body: some View {
        if let open {
            Button { open(id) } label: { label }
        } else {
            NavigationLink(value: id) { label }
        }
    }
}

struct TxnDetailSheet: View {
    let id: UUID
    var onClose: (() -> Void)? = nil
    /// Высота содержимого; до первого замера — примерная.
    @State private var height: CGFloat = 540
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var glass: Bool {
        if #available(iOS 26.0, *) { return !reduceTransparency && !Prefs.solid }
        return false
    }

    /// Лист чуть выше содержимого (ручка и поля). Не помещается — сразу на весь экран.
    private var detents: Set<PresentationDetent> {
        let fit = height + 28
        let screen = UIScreen.main.bounds.height
        return fit >= screen * 0.9 ? [.large] : [.height(fit), .large]
    }

    var body: some View {
        TransactionDetailView(id: id, sheet: true, onHeight: { h in
            if abs(h - height) > 1 { height = h }
        }, onClose: onClose)
        .clipToSheet()
        .environment(\.inGlassSheet, glass)
        .sheetToasts()
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .modifier(SolidSheetBackground(on: !glass))
    }
}

/// Без стекла (iOS 18, «Понижение прозрачности») лист получает сплошной фон приложения.
private struct SolidSheetBackground: ViewModifier {
    var on: Bool
    func body(content: Content) -> some View {
        if on { content.presentationBackground(Palette.bg) } else { content }
    }
}
