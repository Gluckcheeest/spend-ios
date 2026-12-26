import SwiftUI
import PhotosUI

/// Обложки целей: фото хранится рядом с фото желаний, в общей папке приложения.
enum GoalPhotos {
    static func save(_ img: UIImage) -> String? {
        let name = "goal-" + UUID().uuidString + ".jpg"
        guard let url = WishImages.url(name), let data = img.normalized(maxSide: 1600).jpegData(compressionQuality: 0.85) else { return nil }
        try? data.write(to: url)
        return name
    }
    static func remove(_ name: String?) {
        guard let name, let url = WishImages.url(name) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// Фото, заполняющее рамку, с выбранной точкой кадра. С `editable` кадр двигается пальцем.
struct GoalCover: View {
    var image: UIImage
    @Binding var focus: CGPoint
    var editable = false
    @State private var start: CGPoint?

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let iw = max(image.size.width, 1), ih = max(image.size.height, 1)
            let s = max(w / iw, h / ih)
            let dw = iw * s, dh = ih * s
            let ox = max(0, dw - w), oy = max(0, dh - h)
            Image(uiImage: image)
                .resizable()
                .frame(width: dw, height: dh)
                .offset(x: -ox * focus.x, y: -oy * focus.y)
                .frame(width: w, height: h, alignment: .topLeading)
                .clipped()
                .contentShape(Rectangle())
                .highPriorityGesture(DragGesture(minimumDistance: 2)
                    .onChanged { v in
                        let base = start ?? focus
                        if start == nil { start = focus }
                        focus = CGPoint(x: ox > 0 ? min(1, max(0, base.x - v.translation.width / ox)) : 0.5,
                                        y: oy > 0 ? min(1, max(0, base.y - v.translation.height / oy)) : 0.5)
                    }
                    .onEnded { _ in start = nil }, including: editable ? .all : .subviews)
        }
    }
}

extension Goal {
    var coverFocus: CGPoint { CGPoint(x: photoFocusX ?? 0.5, y: photoFocusY ?? 0.5) }
    var coverImage: UIImage? { WishImages.image(photo) }
}

/// Шапка редактора цели с обложкой: фото во всю ширину, снизу затемнение с названием и суммой,
/// значок цели — жетоном в углу. Кадр двигается пальцем.
struct GoalCoverHeader: View {
    @Binding var goal: Goal
    var image: UIImage
    @State private var hinted = false

    var body: some View {
        let tint = Color(hex: goal.colorHex)
        let focus = Binding(get: { goal.coverFocus }, set: { goal.photoFocusX = $0.x; goal.photoFocusY = $0.y })
        ZStack(alignment: .bottomLeading) {
            GoalCover(image: image, focus: focus, editable: true)
            LinearGradient(colors: [.clear, .black.opacity(0.15), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)
            HStack(alignment: .bottom, spacing: DS.s12) {
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(goal.name.isEmpty ? String(localized: "Название цели") : goal.name)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .lineLimit(2)
                    if goal.target > 0 {
                        Text(Money.format(goal.target, goal.currency))
                            .font(.system(.headline, design: .rounded)).monospacedDigit().opacity(0.85)
                            .contentTransition(.numericText(value: goal.target))
                    }
                }
                .foregroundStyle(.white)
                Spacer(minLength: 0)
                Image(systemName: goal.symbol)
                    .font(.system(.title3, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(tint.mix(with: .black, by: 0.1)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1.5))
                    .shadow(color: tint.opacity(0.6), radius: 10)
            }
            .padding(DS.s16)
            .allowsHitTesting(false)
        }
        .overlay(alignment: .topLeading) {
            Label(String(localized: "Потяните, чтобы выбрать кадр"), systemImage: "hand.draw.fill")
                .font(.caption.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, DS.s10).padding(.vertical, DS.s6)
                .background(Capsule().fill(.black.opacity(0.35)))
                .padding(DS.s12)
                .opacity(hinted ? 0 : 1)
                .allowsHitTesting(false)
        }
        .frame(height: 210)
        .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(.white.opacity(0.14)))
        .shadow(color: tint.opacity(0.35), radius: 18, y: 8)
        .task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation(.easeOut(duration: 0.4)) { hinted = true }
        }
        .animation(.snappy, value: goal.target)
    }
}

/// Строка выбора обложки: добавить, заменить или убрать фото.
struct GoalPhotoRow: View {
    @Binding var goal: Goal
    @State private var pick: PhotosPickerItem?
    @State private var working = false

    var body: some View {
        HStack(spacing: DS.s12) {
            PhotosPicker(selection: $pick, matching: .images) {
                IconField(symbol: goal.photo == nil ? "photo.badge.plus" : "photo.on.rectangle") {
                    Text(goal.photo == nil ? String(localized: "Добавить обложку") : String(localized: "Заменить фото"))
                        .foregroundStyle(Palette.control)
                    Spacer(minLength: 0)
                    if working { ProgressView() }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if goal.photo != nil {
                Button(role: .destructive) {
                    withAnimation(.snappy) { goal.photo = nil; goal.photoFocusX = nil; goal.photoFocusY = nil }
                } label: {
                    Image(systemName: "trash").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.coral)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Palette.coral.opacity(0.14)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Убрать фото"))
            }
        }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            working = true
            Task {
                defer { working = false; pick = nil }
                guard let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data),
                      let name = GoalPhotos.save(img) else { return }
                withAnimation(.snappy) { goal.photo = name; goal.photoFocusX = 0.5; goal.photoFocusY = 0.5 }
            }
        }
    }
}
