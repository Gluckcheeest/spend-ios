import PhotosUI
import SwiftUI

/// Фото профиля: один файл в общей папке приложения.
enum AvatarPhoto {
    static let changed = Notification.Name("avatarChanged")
    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroup)?.appendingPathComponent("avatar.jpg")
    }
    static func load() -> UIImage? { url.flatMap { UIImage(contentsOfFile: $0.path) } }
    static func save(_ img: UIImage) {
        guard let url, let data = img.normalized(maxSide: 600).jpegData(compressionQuality: 0.85) else { return }
        try? data.write(to: url)
        NotificationCenter.default.post(name: changed, object: nil)
    }
    static func remove() {
        if let url { try? FileManager.default.removeItem(at: url) }
        NotificationCenter.default.post(name: changed, object: nil)
    }
}

/// Аватар: фото, эмодзи или первая буква имени на цветном фоне.
struct AvatarView: View {
    @Environment(SpendStore.self) private var store
    var size: CGFloat
    @State private var photo: UIImage? = AvatarPhoto.load()

    var body: some View {
        let s = store.settings
        let name = s.userName.trimmingCharacters(in: .whitespaces)
        let color = s.avatarColor == 0 ? Palette.accent : Color(hex: s.avatarColor)
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Circle().fill(LinearGradient(colors: [color, color.mix(with: Palette.coral, by: 0.4)], startPoint: .topLeading, endPoint: .bottomTrailing))
                if !s.avatarEmoji.isEmpty {
                    Text(verbatim: s.avatarEmoji).font(.system(size: size * 0.5))
                } else {
                    Text(verbatim: name.isEmpty ? "?" : String(name.prefix(1)).uppercased())
                        .font(.system(size: size * 0.42, weight: .bold, design: .rounded)).foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .onReceive(NotificationCenter.default.publisher(for: AvatarPhoto.changed)) { _ in photo = AvatarPhoto.load() }
        .accessibilityHidden(true)
    }
}

/// Редактор профиля: фото, эмодзи, цвет и имя.
struct ProfileEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var item: PhotosPickerItem?
    @State private var hasPhoto = AvatarPhoto.load() != nil
    @State private var name = ""
    @State private var bump = 0

    private let emojis = ["", "😎", "🦊", "🐼", "🐯", "🦁", "🐸", "🐙", "🦄", "🐳", "🌵", "🔥", "⚡️", "🌙", "🍀", "🚀", "🎧", "🏄", "⛰️", "💎"]
    private let colors: [UInt32] = [0, 0xF472B6, 0xFB923C, 0xFBBF24, 0x34D399, 0x22D3EE, 0x60A5FA, 0x818CF8, 0xA78BFA, 0x94A3B8]

    var body: some View {
        let s = store.settings
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s20) {
                    VStack(spacing: DS.s12) {
                        ZStack(alignment: .bottomTrailing) {
                            AvatarView(size: 120)
                                .shadow(color: Palette.accent.opacity(0.4), radius: 24)
                                .id(bump)
                                .transition(.scale(scale: 0.85).combined(with: .opacity))
                            PhotosPicker(selection: $item, matching: .images) {
                                Image(systemName: "camera.fill").font(.subheadline.weight(.bold)).foregroundStyle(Palette.onInk)
                                    .frame(width: 38, height: 38).background(Circle().fill(Palette.ink))
                                    .overlay(Circle().strokeBorder(.cutout, lineWidth: 3))
                            }
                            .accessibilityLabel(Text(String(localized: "Выбрать фото")))
                        }
                        TextField(String(localized: "Ваше имя"), text: $name)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .multilineTextAlignment(.center)
                            .submitLabel(.done)
                        if hasPhoto {
                            Button(String(localized: "Убрать фото"), role: .destructive) {
                                AvatarPhoto.remove(); withAnimation(.spring) { hasPhoto = false; bump += 1 }
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                    }
                    .padding(.top, DS.s16)

                    // Эмодзи и цвет — одна компактная карточка: кружки по семь в ряд, выбранный залит выбранным цветом.
                    VStack(alignment: .leading, spacing: DS.s12) {
                        TileHeader(symbol: "face.smiling.inverse", title: String(localized: "Аватар без фото"), tint: Palette.amber)
                        let pick = s.avatarColor == 0 ? Palette.accent : Color(hex: s.avatarColor)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s6), count: 7), spacing: DS.s6) {
                            ForEach(emojis, id: \.self) { e in
                                let on = s.avatarEmoji == e
                                Button {
                                    store.updateSettings { $0.avatarEmoji = e }
                                    withAnimation(.spring(duration: 0.35, bounce: 0.4)) { bump += 1 }
                                } label: {
                                    Group {
                                        if e.isEmpty {
                                            Text(verbatim: String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased().isEmpty ? "Aa" : String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                                                .font(.system(.headline, design: .rounded).weight(.bold))
                                                .foregroundStyle(on ? .white : Palette.ink)
                                        } else {
                                            Text(verbatim: e).font(.title3)
                                        }
                                    }
                                    .frame(width: 42, height: 42)
                                    .background(Circle().fill(on ? pick.opacity(e.isEmpty ? 1 : 0.28) : Palette.ink.opacity(0.04)))
                                    .overlay(Circle().strokeBorder(on ? pick : .clear, lineWidth: 2))
                                    .scaleEffect(on ? 1.06 : 1)
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                        Divider().opacity(0.4)
                        HStack(spacing: DS.s6) {
                            ForEach(colors, id: \.self) { c in
                                let on = s.avatarColor == c
                                Button {
                                    store.updateSettings { $0.avatarColor = c }
                                    withAnimation(.spring(duration: 0.35, bounce: 0.4)) { bump += 1 }
                                } label: {
                                    Circle().fill(c == 0 ? Palette.accent : Color(hex: c))
                                        .frame(width: 24, height: 24)
                                        .overlay(Circle().strokeBorder(Palette.ink, lineWidth: on ? 2 : 0).padding(-4))
                                        .overlay { if on { Image(systemName: "checkmark").font(.caption2.weight(.heavy)).foregroundStyle(.white) } }
                                        .frame(maxWidth: .infinity).frame(height: 34)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                        Text(String(localized: "Цвет и эмодзи видны, когда нет фото.")).font(.caption).foregroundStyle(Palette.muted)
                    }
                    .card()
                    .sensoryFeedback(.selection, trigger: bump)

                    ProfileAccountSection()
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            }
            .backdrop(Palette.accent)
            .navigationTitle(String(localized: "Профиль"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save(); dismiss() }.fontWeight(.semibold)
                }
            }
            .onAppear { name = store.settings.userName }
            .onDisappear { save() }
            .onChange(of: item) { _, it in
                guard let it else { return }
                Task {
                    if let data = try? await it.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        AvatarPhoto.save(img)
                        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { hasPhoto = true; bump += 1 }
                    }
                    item = nil
                }
            }
            .sensoryFeedback(.selection, trigger: bump)
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n != store.settings.userName { store.updateSettings { $0.userName = n } }
    }
}
