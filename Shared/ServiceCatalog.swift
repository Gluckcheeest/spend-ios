import SwiftUI

// MARK: - Каталог сервисов подписок
//
// Логотипы сервисов — чужие товарные знаки, поэтому в приложении их нет. У каждого сервиса свой
// фирменный цвет и знак: буквы или подходящий SF Symbol. Человек может поставить своё фото.

enum SubCat: String, Codable, CaseIterable, Identifiable, Hashable {
    case ai, apple, audio, career, cloud, communication, creator, dating, delivery, design, developer,
         education, finance, fitness, gaming, mobility, music, news, productivity, reading, security,
         shopping, social, streaming, telecom, utilities, video, wellness, writing, housing, other
    var id: String { rawValue }

    var title: String {
        switch self {
        case .ai: return String(localized: "ИИ")
        case .apple: return String(localized: "Сервисы Apple")
        case .audio: return String(localized: "Аудиокниги")
        case .career: return String(localized: "Карьера")
        case .cloud: return String(localized: "Облако")
        case .communication: return String(localized: "Общение")
        case .creator: return String(localized: "Авторы")
        case .dating: return String(localized: "Знакомства")
        case .delivery: return String(localized: "Доставка")
        case .design: return String(localized: "Дизайн")
        case .developer: return String(localized: "Разработка")
        case .education: return String(localized: "Обучение")
        case .finance: return String(localized: "Финансы")
        case .fitness: return String(localized: "Фитнес")
        case .gaming: return String(localized: "Игры")
        case .mobility: return String(localized: "Поездки")
        case .music: return String(localized: "Музыка")
        case .news: return String(localized: "Новости")
        case .productivity: return String(localized: "Продуктивность")
        case .reading: return String(localized: "Чтение")
        case .security: return String(localized: "Безопасность")
        case .shopping: return String(localized: "Покупки")
        case .social: return String(localized: "Соцсети")
        case .streaming: return String(localized: "Кино и сериалы")
        case .telecom: return String(localized: "Связь")
        case .utilities: return String(localized: "Утилиты")
        case .video: return String(localized: "Видео")
        case .wellness: return String(localized: "Здоровье")
        case .writing: return String(localized: "Тексты")
        case .housing: return String(localized: "Жильё и счета")
        case .other: return String(localized: "Другое")
        }
    }

    var symbol: String {
        switch self {
        case .ai: return "sparkles"
        case .apple: return "apple.logo"
        case .audio: return "headphones"
        case .career: return "briefcase.fill"
        case .cloud: return "icloud.fill"
        case .communication: return "bubble.left.and.bubble.right.fill"
        case .creator: return "heart.circle.fill"
        case .dating: return "heart.fill"
        case .delivery: return "bag.fill"
        case .design: return "paintpalette.fill"
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .education: return "graduationcap.fill"
        case .finance: return "chart.line.uptrend.xyaxis"
        case .fitness: return "figure.run"
        case .gaming: return "gamecontroller.fill"
        case .mobility: return "car.fill"
        case .music: return "music.note"
        case .news: return "newspaper.fill"
        case .productivity: return "checklist"
        case .reading: return "book.fill"
        case .security: return "lock.shield.fill"
        case .shopping: return "cart.fill"
        case .social: return "person.2.fill"
        case .streaming: return "play.tv.fill"
        case .telecom: return "antenna.radiowaves.left.and.right"
        case .utilities: return "wrench.and.screwdriver.fill"
        case .video: return "play.rectangle.fill"
        case .wellness: return "leaf.fill"
        case .writing: return "pencil.line"
        case .housing: return "house.fill"
        case .other: return "square.grid.2x2.fill"
        }
    }

    var color: UInt32 {
        switch self {
        case .ai: return 0x8B5CF6
        case .apple: return 0x9CA3AF
        case .audio: return 0xF59E0B
        case .career: return 0x0A66C2
        case .cloud: return 0x3B82F6
        case .communication: return 0x22D3EE
        case .creator: return 0xF97316
        case .dating: return 0xF43F5E
        case .delivery: return 0x10B981
        case .design: return 0xEC4899
        case .developer: return 0x64748B
        case .education: return 0x84CC16
        case .finance: return 0x14B8A6
        case .fitness: return 0xEF4444
        case .gaming: return 0x6366F1
        case .mobility: return 0x34D399
        case .music: return 0x1DB954
        case .news: return 0xA8A29E
        case .productivity: return 0x60A5FA
        case .reading: return 0xFBBF24
        case .security: return 0x0EA5E9
        case .shopping: return 0xFF9900
        case .social: return 0x94A3B8
        case .streaming: return 0xE11D48
        case .telecom: return 0xF472B6
        case .utilities: return 0xA78BFA
        case .video: return 0xFF3B30
        case .wellness: return 0x4ADE80
        case .writing: return 0x2DD4BF
        case .housing: return 0xF59E0B
        case .other: return 0x818CF8
        }
    }
}

struct ServiceInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let cat: SubCat
    /// Фирменный цвет сервиса.
    let color: UInt32
    /// Знак на плашке: 1–3 буквы или имя SF Symbol (если есть точка).
    let glyph: String
    var popular = false
    /// Другие названия для поиска и распознавания: «YouTube» → YouTube Premium.
    var aliases: [String] = []

    var isSymbol: Bool { glyph.contains(".") || glyph.count > 3 }
}

enum ServiceCatalog {
    static let all: [ServiceInfo] = [
        // ИИ
        .init(id: "chatgpt", name: "ChatGPT Plus", cat: .ai, color: 0x10A37F, glyph: "GPT", popular: true, aliases: ["ChatGPT", "OpenAI"]),
        .init(id: "claude", name: "Claude Pro", cat: .ai, color: 0xD97757, glyph: "asterisk", popular: true, aliases: ["Claude", "Anthropic"]),
        .init(id: "cursor", name: "Cursor Pro", cat: .ai, color: 0x27272A, glyph: "cube.fill", popular: true, aliases: ["Cursor"]),
        .init(id: "gemini", name: "Google Gemini", cat: .ai, color: 0x4285F4, glyph: "sparkle", aliases: ["Gemini", "Gemini Advanced", "Google AI Pro"]),
        .init(id: "copilot", name: "Microsoft Copilot Pro", cat: .ai, color: 0x7C3AED, glyph: "Co", aliases: ["Copilot"]),
        .init(id: "perplexity", name: "Perplexity Pro", cat: .ai, color: 0x20808D, glyph: "Px", aliases: ["Perplexity"]),
        .init(id: "midjourney", name: "Midjourney", cat: .ai, color: 0x3F3F46, glyph: "sailboat.fill"),
        .init(id: "elevenlabs", name: "ElevenLabs", cat: .ai, color: 0x18181B, glyph: "waveform"),
        .init(id: "ideogram", name: "Ideogram", cat: .ai, color: 0x1F2937, glyph: "Id"),
        .init(id: "jasper", name: "Jasper", cat: .ai, color: 0x8B5CF6, glyph: "J"),
        .init(id: "leonardo", name: "Leonardo AI", cat: .ai, color: 0x6D28D9, glyph: "Le"),
        .init(id: "poe", name: "Poe", cat: .ai, color: 0x7C3AED, glyph: "Po"),
        .init(id: "runway", name: "Runway", cat: .ai, color: 0x111827, glyph: "R"),
        .init(id: "suno", name: "Suno Pro", cat: .ai, color: 0x292524, glyph: "Su", aliases: ["Suno"]),
        .init(id: "higgsfield", name: "Higgsfield", cat: .ai, color: 0x84CC16, glyph: "Hf"),
        .init(id: "grok", name: "SuperGrok", cat: .ai, color: 0x27272A, glyph: "Gk", aliases: ["Grok"]),
        // Apple
        .init(id: "icloud", name: "iCloud+", cat: .apple, color: 0x3B9CFF, glyph: "icloud.fill", popular: true, aliases: ["iCloud", "Apple iCloud"]),
        .init(id: "appleone", name: "Apple One", cat: .apple, color: 0x27272A, glyph: "1", popular: true),
        .init(id: "applemusic", name: "Apple Music", cat: .apple, color: 0xFA2D48, glyph: "music.note", popular: true),
        .init(id: "appletv", name: "Apple TV+", cat: .apple, color: 0x1C1C1E, glyph: "tv.fill", aliases: ["Apple TV"]),
        .init(id: "arcade", name: "Apple Arcade", cat: .apple, color: 0xFF4F5E, glyph: "gamecontroller.fill"),
        .init(id: "fitnessplus", name: "Apple Fitness+", cat: .apple, color: 0xA3E635, glyph: "figure.run"),
        .init(id: "applenews", name: "Apple News+", cat: .apple, color: 0xF43F5E, glyph: "newspaper.fill"),
        .init(id: "applecare", name: "AppleCare+", cat: .apple, color: 0xE5E7EB, glyph: "shield.lefthalf.filled", aliases: ["Apple Care+"]),
        .init(id: "appledev", name: "Apple Developer Program", cat: .apple, color: 0x0A84FF, glyph: "hammer.fill", aliases: ["Apple Developer"]),
        .init(id: "itunesmatch", name: "iTunes Match", cat: .apple, color: 0xC084FC, glyph: "music.note.list"),
        // Аудио, карьера
        .init(id: "audible", name: "Audible", cat: .audio, color: 0xF8991C, glyph: "headphones"),
        .init(id: "linkedin", name: "LinkedIn Premium", cat: .career, color: 0x0A66C2, glyph: "in", popular: true, aliases: ["LinkedIn"]),
        // Облако
        .init(id: "googleone", name: "Google One", cat: .cloud, color: 0x34A853, glyph: "G1", aliases: ["Google Drive", "Google Storage"]),
        .init(id: "dropbox", name: "Dropbox", cat: .cloud, color: 0x0061FF, glyph: "shippingbox.fill"),
        .init(id: "onedrive", name: "OneDrive", cat: .cloud, color: 0x0078D4, glyph: "cloud.fill"),
        .init(id: "box", name: "Box", cat: .cloud, color: 0x0061D5, glyph: "box"),
        .init(id: "mega", name: "MEGA", cat: .cloud, color: 0xD9272E, glyph: "M"),
        .init(id: "pcloud", name: "pCloud", cat: .cloud, color: 0x17BED0, glyph: "P"),
        .init(id: "protondrive", name: "Proton Drive", cat: .cloud, color: 0x6D4AFF, glyph: "folder.fill"),
        // Общение
        .init(id: "telegram", name: "Telegram Premium", cat: .communication, color: 0x2AABEE, glyph: "paperplane.fill", aliases: ["Telegram"]),
        .init(id: "discord", name: "Discord Nitro", cat: .communication, color: 0x5865F2, glyph: "Di", aliases: ["Discord", "Nitro"]),
        .init(id: "slack", name: "Slack Pro", cat: .communication, color: 0x4A154B, glyph: "number", aliases: ["Slack"]),
        .init(id: "zoom", name: "Zoom Pro", cat: .communication, color: 0x0B5CFF, glyph: "video.fill", aliases: ["Zoom"]),
        // Авторы, знакомства, доставка
        .init(id: "patreon", name: "Patreon", cat: .creator, color: 0xFF424D, glyph: "P"),
        .init(id: "boosty", name: "Boosty", cat: .creator, color: 0xF15F2C, glyph: "B"),
        .init(id: "tinder", name: "Tinder", cat: .dating, color: 0xFE3C72, glyph: "flame.fill"),
        .init(id: "bumble", name: "Bumble", cat: .dating, color: 0xFFC629, glyph: "hexagon.fill"),
        .init(id: "hinge", name: "Hinge", cat: .dating, color: 0x3F3F46, glyph: "H"),
        .init(id: "wolt", name: "Wolt+", cat: .delivery, color: 0x009DE0, glyph: "W", aliases: ["Wolt"]),
        .init(id: "glovo", name: "Glovo Prime", cat: .delivery, color: 0xFFC244, glyph: "Gl", aliases: ["Glovo"]),
        .init(id: "doordash", name: "DoorDash DashPass", cat: .delivery, color: 0xEB1700, glyph: "DD", aliases: ["DoorDash", "DashPass"]),
        .init(id: "boltfood", name: "Bolt Food+", cat: .delivery, color: 0x34D186, glyph: "BF"),
        // Дизайн
        .init(id: "adobe", name: "Adobe Creative Cloud", cat: .design, color: 0xDA1F26, glyph: "Cc", aliases: ["Adobe", "Adobe Cloud", "Photoshop", "Lightroom"]),
        .init(id: "canva", name: "Canva Pro", cat: .design, color: 0x7D2AE8, glyph: "C", aliases: ["Canva"]),
        .init(id: "figma", name: "Figma", cat: .design, color: 0xA259FF, glyph: "F"),
        .init(id: "framer", name: "Framer", cat: .design, color: 0x0099FF, glyph: "Fr"),
        // Разработка
        .init(id: "copilotgh", name: "GitHub Copilot", cat: .developer, color: 0x24292F, glyph: "GH", aliases: ["Copilot GitHub"]),
        .init(id: "github", name: "GitHub Pro", cat: .developer, color: 0x24292F, glyph: "GH", aliases: ["GitHub"]),
        .init(id: "gitlab", name: "GitLab Premium", cat: .developer, color: 0xFC6D26, glyph: "GL", aliases: ["GitLab"]),
        .init(id: "vercel", name: "Vercel Pro", cat: .developer, color: 0x111111, glyph: "triangle.fill", aliases: ["Vercel"]),
        .init(id: "digitalocean", name: "DigitalOcean", cat: .developer, color: 0x0080FF, glyph: "DO"),
        .init(id: "heroku", name: "Heroku", cat: .developer, color: 0x430098, glyph: "Hk"),
        .init(id: "jetbrains", name: "JetBrains All Products", cat: .developer, color: 0x000000, glyph: "JB", aliases: ["JetBrains"]),
        .init(id: "linear", name: "Linear", cat: .developer, color: 0x5E6AD2, glyph: "Li"),
        .init(id: "mongodb", name: "MongoDB Atlas", cat: .developer, color: 0x00ED64, glyph: "leaf.fill", aliases: ["MongoDB"]),
        .init(id: "replit", name: "Replit Core", cat: .developer, color: 0xF26207, glyph: "Re", aliases: ["Replit"]),
        .init(id: "supabase", name: "Supabase Pro", cat: .developer, color: 0x3ECF8E, glyph: "bolt.fill", aliases: ["Supabase"]),
        .init(id: "cloudflare", name: "Cloudflare", cat: .developer, color: 0xF38020, glyph: "cloud.fill"),
        // Обучение
        .init(id: "duolingo", name: "Duolingo Super", cat: .education, color: 0x58CC02, glyph: "Du", aliases: ["Duolingo", "Super Duolingo"]),
        .init(id: "babbel", name: "Babbel", cat: .education, color: 0xFF6B00, glyph: "B"),
        .init(id: "brilliant", name: "Brilliant", cat: .education, color: 0x111827, glyph: "Br"),
        .init(id: "codecademy", name: "Codecademy Pro", cat: .education, color: 0x10162F, glyph: "C_", aliases: ["Codecademy"]),
        .init(id: "coursera", name: "Coursera Plus", cat: .education, color: 0x0056D2, glyph: "Co", aliases: ["Coursera"]),
        .init(id: "masterclass", name: "MasterClass", cat: .education, color: 0xE32B3F, glyph: "MC"),
        .init(id: "skillshare", name: "Skillshare", cat: .education, color: 0x00FF84, glyph: "Sk"),
        // Финансы
        .init(id: "revolut", name: "Revolut", cat: .finance, color: 0x191C1F, glyph: "R", aliases: ["Revolut Premium", "Revolut Metal", "Revolut Plus"]),
        .init(id: "tradingview", name: "TradingView", cat: .finance, color: 0x131722, glyph: "TV", aliases: ["TradingView Essential"]),
        .init(id: "ynab", name: "YNAB", cat: .finance, color: 0x2B4DDB, glyph: "Y"),
        // Фитнес
        .init(id: "strava", name: "Strava", cat: .fitness, color: 0xFC4C02, glyph: "St"),
        .init(id: "peloton", name: "Peloton", cat: .fitness, color: 0xDF1C2F, glyph: "P", aliases: ["Peloton Digital"]),
        .init(id: "fitbod", name: "Fitbod", cat: .fitness, color: 0xD7263D, glyph: "Fb"),
        .init(id: "myfitnesspal", name: "MyFitnessPal Premium", cat: .fitness, color: 0x0070F0, glyph: "fork.knife", aliases: ["MyFitnessPal"]),
        .init(id: "whoop", name: "WHOOP", cat: .fitness, color: 0x1F1F1F, glyph: "W"),
        // Игры
        .init(id: "psplus", name: "PlayStation Plus", cat: .gaming, color: 0x003791, glyph: "PS", aliases: ["PS Plus", "Playstation Plus"]),
        .init(id: "xbox", name: "Xbox Game Pass", cat: .gaming, color: 0x107C10, glyph: "X", aliases: ["Game Pass", "Xbox"]),
        .init(id: "nintendo", name: "Nintendo Switch Online", cat: .gaming, color: 0xE60012, glyph: "NS", aliases: ["Nintendo Online", "Nintendo"]),
        .init(id: "eaplay", name: "EA Play", cat: .gaming, color: 0xFF4747, glyph: "EA"),
        .init(id: "ubisoft", name: "Ubisoft+", cat: .gaming, color: 0x0070FF, glyph: "U+", aliases: ["Ubisoft"]),
        .init(id: "fortnite", name: "Fortnite Crew", cat: .gaming, color: 0x9D4DFF, glyph: "Fn", aliases: ["Fortnite"]),
        .init(id: "googleplaypass", name: "Google Play Pass", cat: .gaming, color: 0x01875F, glyph: "play.fill", aliases: ["Google Play"]),
        // Поездки
        .init(id: "uberone", name: "Uber One", cat: .mobility, color: 0x000000, glyph: "U1", aliases: ["Uber"]),
        .init(id: "bolt", name: "Bolt Plus", cat: .mobility, color: 0x34D186, glyph: "Bo", aliases: ["Bolt"]),
        .init(id: "lyft", name: "Lyft Pink", cat: .mobility, color: 0xFF00BF, glyph: "Ly", aliases: ["Lyft"]),
        // Музыка
        .init(id: "spotify", name: "Spotify", cat: .music, color: 0x1DB954, glyph: "wave.3.right", popular: true, aliases: ["Spotify Premium"]),
        .init(id: "youtubemusic", name: "YouTube Music", cat: .music, color: 0xFF0000, glyph: "music.note"),
        .init(id: "deezer", name: "Deezer", cat: .music, color: 0xA238FF, glyph: "Dz"),
        .init(id: "tidal", name: "TIDAL", cat: .music, color: 0x000000, glyph: "T"),
        .init(id: "soundcloud", name: "SoundCloud Go+", cat: .music, color: 0xFF5500, glyph: "cloud.fill", aliases: ["SoundCloud"]),
        .init(id: "amazonmusic", name: "Amazon Music", cat: .music, color: 0x25D1DA, glyph: "music.note"),
        .init(id: "pandora", name: "Pandora", cat: .music, color: 0x3668FF, glyph: "P"),
        // Новости
        .init(id: "nyt", name: "The New York Times", cat: .news, color: 0x121212, glyph: "T", aliases: ["NYT", "New York Times"]),
        .init(id: "wsj", name: "The Wall Street Journal", cat: .news, color: 0x0B0B0B, glyph: "WSJ", aliases: ["WSJ"]),
        .init(id: "athletic", name: "The Athletic", cat: .news, color: 0x1A1A1A, glyph: "A"),
        .init(id: "substack", name: "Substack", cat: .news, color: 0xFF6719, glyph: "bookmark.fill"),
        .init(id: "medium", name: "Medium", cat: .writing, color: 0x000000, glyph: "Me", aliases: ["Medium Member"]),
        // Продуктивность
        .init(id: "notion", name: "Notion", cat: .productivity, color: 0x2F2F2F, glyph: "N"),
        .init(id: "m365", name: "Microsoft 365", cat: .productivity, color: 0xD83B01, glyph: "365", aliases: ["Office 365", "Office"]),
        .init(id: "evernote", name: "Evernote", cat: .productivity, color: 0x00A82D, glyph: "E"),
        .init(id: "obsidian", name: "Obsidian Sync", cat: .productivity, color: 0x7C3AED, glyph: "diamond.fill", aliases: ["Obsidian"]),
        .init(id: "raycast", name: "Raycast Pro", cat: .productivity, color: 0xFF6363, glyph: "Ra", aliases: ["Raycast"]),
        .init(id: "readwise", name: "Readwise", cat: .productivity, color: 0x111111, glyph: "R"),
        .init(id: "todoist", name: "Todoist", cat: .productivity, color: 0xE44332, glyph: "checklist"),
        .init(id: "trello", name: "Trello", cat: .productivity, color: 0x0079BF, glyph: "rectangle.split.2x1.fill"),
        .init(id: "superhuman", name: "Superhuman", cat: .productivity, color: 0x4C1D95, glyph: "envelope.fill"),
        .init(id: "setapp", name: "Setapp", cat: .utilities, color: 0x3D3D46, glyph: "square.grid.3x3.fill"),
        .init(id: "waterminder", name: "WaterMinder", cat: .utilities, color: 0x22B0F0, glyph: "drop.fill", aliases: ["Water Minder"]),
        // Чтение
        .init(id: "kindle", name: "Kindle Unlimited", cat: .reading, color: 0x232F3E, glyph: "book.fill", aliases: ["Kindle"]),
        .init(id: "scribd", name: "Scribd", cat: .reading, color: 0x1E7B85, glyph: "S"),
        .init(id: "bookmate", name: "Bookmate", cat: .reading, color: 0xFF5C35, glyph: "Bm"),
        // Безопасность
        .init(id: "1password", name: "1Password", cat: .security, color: 0x0572EC, glyph: "key.fill", popular: true),
        .init(id: "bitwarden", name: "Bitwarden Premium", cat: .security, color: 0x175DDC, glyph: "shield.fill", aliases: ["Bitwarden"]),
        .init(id: "dashlane", name: "Dashlane", cat: .security, color: 0x0E353D, glyph: "Da"),
        .init(id: "nordvpn", name: "NordVPN", cat: .security, color: 0x4687FF, glyph: "mountain.2.fill", aliases: ["Nord"]),
        .init(id: "expressvpn", name: "ExpressVPN", cat: .security, color: 0xDA3940, glyph: "E"),
        .init(id: "surfshark", name: "Surfshark", cat: .security, color: 0x178A9E, glyph: "S"),
        .init(id: "protonmail", name: "Proton Mail Plus", cat: .security, color: 0x6D4AFF, glyph: "envelope.fill", aliases: ["Proton Mail", "Proton"]),
        .init(id: "protonpass", name: "Proton Pass", cat: .security, color: 0x9D6CFF, glyph: "key.fill"),
        // Покупки
        .init(id: "amazonprime", name: "Amazon Prime", cat: .shopping, color: 0x00A8E1, glyph: "cart.fill", aliases: ["Prime", "Amazone Prime"]),
        .init(id: "walmart", name: "Walmart+", cat: .shopping, color: 0x0071CE, glyph: "W+"),
        .init(id: "etsy", name: "Etsy Plus", cat: .shopping, color: 0xF1641E, glyph: "Et", aliases: ["Etsy"]),
        // Соцсети
        .init(id: "xpremium", name: "X Premium", cat: .social, color: 0x000000, glyph: "X", aliases: ["Twitter", "Twitter/X", "X"]),
        .init(id: "metaverified", name: "Meta Verified", cat: .social, color: 0xE1306C, glyph: "checkmark.seal.fill", aliases: ["Instagram", "Facebook"]),
        .init(id: "snapchat", name: "Snapchat+", cat: .social, color: 0xFFFC00, glyph: "Sn", aliases: ["Snapchat"]),
        // Кино и сериалы
        .init(id: "netflix", name: "Netflix", cat: .streaming, color: 0xE50914, glyph: "N", popular: true),
        .init(id: "primevideo", name: "Prime Video", cat: .streaming, color: 0x1A98FF, glyph: "play.fill", popular: true, aliases: ["Amazon Prime Video"]),
        .init(id: "disney", name: "Disney+", cat: .streaming, color: 0x113CCF, glyph: "D+", aliases: ["Disney"]),
        .init(id: "hbomax", name: "HBO Max", cat: .streaming, color: 0x5822B4, glyph: "HBO", aliases: ["Max", "HBO"]),
        .init(id: "hulu", name: "Hulu", cat: .streaming, color: 0x1CE783, glyph: "H"),
        .init(id: "paramount", name: "Paramount+", cat: .streaming, color: 0x0064FF, glyph: "P+", aliases: ["Paramount"]),
        .init(id: "crunchyroll", name: "Crunchyroll", cat: .streaming, color: 0xF47521, glyph: "Cr"),
        .init(id: "mubi", name: "MUBI", cat: .streaming, color: 0x001489, glyph: "Mu"),
        .init(id: "twitch", name: "Twitch Turbo", cat: .streaming, color: 0x9146FF, glyph: "Tw", aliases: ["Twitch"]),
        .init(id: "fubo", name: "Fubo", cat: .streaming, color: 0xE4002B, glyph: "fu", aliases: ["fuboTV", "Fubotv"]),
        .init(id: "megogo", name: "MEGOGO", cat: .streaming, color: 0x1E88E5, glyph: "Mg"),
        .init(id: "voyo", name: "VOYO", cat: .streaming, color: 0xE30613, glyph: "V"),
        // Связь
        .init(id: "vodafone", name: "Vodafone", cat: .telecom, color: 0xE60000, glyph: "V"),
        .init(id: "lifecell", name: "lifecell", cat: .telecom, color: 0xFFC800, glyph: "L"),
        .init(id: "orange", name: "Orange", cat: .telecom, color: 0xFF7900, glyph: "O"),
        .init(id: "digi", name: "Digi", cat: .telecom, color: 0x005EB8, glyph: "Di"),
        .init(id: "kyivstar", name: "Kyivstar", cat: .telecom, color: 0x00A3E0, glyph: "K"),
        // Видео
        .init(id: "youtube", name: "YouTube Premium", cat: .video, color: 0xFF0000, glyph: "play.rectangle.fill", popular: true, aliases: ["YouTube"]),
        // Здоровье и благополучие
        .init(id: "calm", name: "Calm", cat: .wellness, color: 0x4B7BEC, glyph: "Ca"),
        .init(id: "headspace", name: "Headspace", cat: .wellness, color: 0xF47D31, glyph: "circle.fill"),
        .init(id: "noom", name: "Noom", cat: .wellness, color: 0xFA5639, glyph: "No"),
        .init(id: "flo", name: "Flo", cat: .wellness, color: 0xFF5C8A, glyph: "Fl"),
        .init(id: "wwf", name: "WWF", cat: .other, color: 0x000000, glyph: "pawprint.fill"),
        // Тексты
        .init(id: "grammarly", name: "Grammarly", cat: .writing, color: 0x15C39A, glyph: "G"),
        // Международный каталог
        .init(id: "three3", name: "3", cat: .telecom, color: 0xF26B21, glyph: "3"),
        .init(id: "3hk", name: "3HK", cat: .telecom, color: 0x7B4FD6, glyph: "3H"),
        .init(id: "a1", name: "A1", cat: .telecom, color: 0xDA291C, glyph: "A1"),
        .init(id: "abema", name: "ABEMA", cat: .streaming, color: 0x000000, glyph: "AB"),
        .init(id: "acdsee", name: "ACDSee", cat: .design, color: 0xE8892B, glyph: "AC"),
        .init(id: "acorns", name: "Acorns", cat: .finance, color: 0x6CC24A, glyph: "Ac"),
        .init(id: "ad", name: "AD", cat: .news, color: 0xD52B1E, glyph: "AD"),
        .init(id: "aftenposten", name: "Aftenposten", cat: .news, color: 0x0B1D3A, glyph: "Af"),
        .init(id: "aftonbladetplus", name: "Aftonbladet Plus", cat: .news, color: 0xF5DA00, glyph: "AP"),
        .init(id: "allurebeautybox", name: "Allure Beauty Box", cat: .shopping, color: 0xE0566B, glyph: "AB"),
        .init(id: "altibox", name: "Altibox", cat: .telecom, color: 0xE2422E, glyph: "Al"),
        .init(id: "americanairlines", name: "American Airlines", cat: .mobility, color: 0x0078D2, glyph: "AA"),
        .init(id: "americanexpress", name: "American Express", cat: .finance, color: 0x2E77BC, glyph: "AE"),
        .init(id: "anylist", name: "AnyList", cat: .productivity, color: 0x3A8EDB, glyph: "An"),
        .init(id: "anytimefitness", name: "Anytime Fitness", cat: .fitness, color: 0x5E2590, glyph: "AF"),
        .init(id: "astroaso", name: "Astro ASO", cat: .developer, color: 0x5B2BBF, glyph: "AA"),
        .init(id: "att", name: "AT&T", cat: .telecom, color: 0x00A8E0, glyph: "AT"),
        .init(id: "atresplayer", name: "atresplayer", cat: .streaming, color: 0xE8304A, glyph: "at"),
        .init(id: "au", name: "au", cat: .telecom, color: 0xEB5505, glyph: "au"),
        .init(id: "avgantivirus", name: "AVG Antivirus", cat: .security, color: 0x1B4F9E, glyph: "AA"),
        .init(id: "bahncard", name: "BahnCard", cat: .mobility, color: 0xEC0016, glyph: "Ba"),
        .init(id: "barkbox", name: "BarkBox", cat: .shopping, color: 0x1F5FA8, glyph: "Ba"),
        .init(id: "base", name: "BASE", cat: .shopping, color: 0x3AA39A, glyph: "BA"),
        .init(id: "basicfit", name: "Basic-Fit", cat: .fitness, color: 0xF07D28, glyph: "BF"),
        .init(id: "bear", name: "Bear", cat: .writing, color: 0xDE4C4F, glyph: "Be"),
        .init(id: "bell", name: "Bell", cat: .telecom, color: 0x005AA9, glyph: "Be"),
        .init(id: "berlingske", name: "Berlingske", cat: .news, color: 0x000000, glyph: "Be"),
        .init(id: "bestbuy", name: "Best Buy", cat: .shopping, color: 0x0046BE, glyph: "BB"),
        .init(id: "betterhelp", name: "BetterHelp", cat: .wellness, color: 0x3E7C4F, glyph: "Be"),
        .init(id: "bildplus", name: "BILDplus", cat: .news, color: 0xDD0000, glyph: "BI"),
        .init(id: "binge", name: "Binge", cat: .streaming, color: 0x5A2FE0, glyph: "Bi"),
        .init(id: "birchbox", name: "Birchbox", cat: .shopping, color: 0xD94141, glyph: "Bi"),
        .init(id: "bitdefender", name: "Bitdefender", cat: .security, color: 0xED1C24, glyph: "Bi"),
        .init(id: "bjswholesaleclub", name: "BJ's Wholesale Club", cat: .shopping, color: 0xC8102E, glyph: "BW"),
        .init(id: "bloomberg", name: "Bloomberg", cat: .news, color: 0x000000, glyph: "Bl"),
        .init(id: "blueapron", name: "Blue Apron", cat: .delivery, color: 0x0F346C, glyph: "BA"),
        .init(id: "bookbeat", name: "BookBeat", cat: .audio, color: 0xC9A7F5, glyph: "Bo"),
        .init(id: "bookmarkninja", name: "Bookmark Ninja", cat: .productivity, color: 0x222222, glyph: "BN"),
        .init(id: "bouyguestelecom", name: "Bouygues Telecom", cat: .telecom, color: 0x009DCC, glyph: "BT"),
        .init(id: "bt", name: "BT", cat: .telecom, color: 0x5514B4, glyph: "BT"),
        .init(id: "busuu", name: "Busuu", cat: .education, color: 0x1F64E0, glyph: "Bu"),
        .init(id: "camcard", name: "CamCard", cat: .productivity, color: 0x3CB4F0, glyph: "Ca"),
        .init(id: "canal", name: "CANAL+", cat: .streaming, color: 0x000000, glyph: "CA"),
        .init(id: "canonerai", name: "Canone Rai", cat: .housing, color: 0x0A2E9E, glyph: "CR"),
        .init(id: "catchplay", name: "CATCHPLAY+", cat: .streaming, color: 0xF0782A, glyph: "CA"),
        .init(id: "cbcgem", name: "CBC Gem", cat: .streaming, color: 0xD52B1E, glyph: "CG"),
        .init(id: "chocozap", name: "chocoZAP", cat: .fitness, color: 0xF5D400, glyph: "ch"),
        .init(id: "clarovideo", name: "Claro video", cat: .streaming, color: 0xDA291C, glyph: "CV"),
        .init(id: "clear", name: "Clear+", cat: .mobility, color: 0x0B1F5C, glyph: "Cl"),
        .init(id: "corrieredellasera", name: "Corriere della Sera", cat: .news, color: 0x1C3F94, glyph: "CD"),
        .init(id: "costco", name: "Costco", cat: .shopping, color: 0xE31837, glyph: "Co"),
        .init(id: "courrierinternational", name: "Courrier International", cat: .news, color: 0xF5D300, glyph: "CI"),
        .init(id: "craft", name: "Craft", cat: .productivity, color: 0x2D3C7C, glyph: "Cr"),
        .init(id: "crave", name: "Crave", cat: .streaming, color: 0x1B6EF3, glyph: "Cr"),
        .init(id: "csl", name: "csl", cat: .telecom, color: 0xF0AA2A, glyph: "cs"),
        .init(id: "cyberghostvpn", name: "CyberGhost VPN", cat: .security, color: 0xFFCC00, glyph: "CV"),
        .init(id: "dagensnyheter", name: "Dagens Nyheter", cat: .news, color: 0xD52B1E, glyph: "DN"),
        .init(id: "dailyharvest", name: "Daily Harvest", cat: .delivery, color: 0x000000, glyph: "DH"),
        .init(id: "dan", name: "DAN", cat: .delivery, color: 0xD93340, glyph: "DA"),
        .init(id: "dayone", name: "Day One", cat: .writing, color: 0x44C0FF, glyph: "DO"),
        .init(id: "dazn", name: "DAZN", cat: .streaming, color: 0x0C161C, glyph: "DA"),
        .init(id: "destandaard", name: "De Standaard", cat: .news, color: 0xD52B1E, glyph: "DS"),
        .init(id: "detelegraaf", name: "De Telegraaf", cat: .news, color: 0x2D5AA8, glyph: "DT"),
        .init(id: "devolkskrant", name: "de Volkskrant", cat: .news, color: 0x000000, glyph: "DV"),
        .init(id: "deliveroo", name: "Deliveroo", cat: .delivery, color: 0x00CCBC, glyph: "De"),
        .init(id: "deltaskymiles", name: "Delta SkyMiles", cat: .mobility, color: 0xC8102E, glyph: "DS"),
        .init(id: "deutschlandticket", name: "Deutschlandticket", cat: .mobility, color: 0xA01C3C, glyph: "De"),
        .init(id: "directoryopus", name: "Directory Opus", cat: .utilities, color: 0xF5C400, glyph: "DO"),
        .init(id: "discovery", name: "Discovery+", cat: .streaming, color: 0x0C2340, glyph: "Di"),
        .init(id: "dmmtv", name: "DMM TV", cat: .streaming, color: 0xFFE600, glyph: "DT"),
        .init(id: "dn", name: "DN", cat: .news, color: 0x0B2A5A, glyph: "DN"),
        .init(id: "dna", name: "DNA", cat: .telecom, color: 0xE6006E, glyph: "DN"),
        .init(id: "docomo", name: "docomo", cat: .telecom, color: 0xCC0033, glyph: "do"),
        .init(id: "dollarshaveclub", name: "Dollar Shave Club", cat: .shopping, color: 0x0B1F3A, glyph: "DS"),
        .init(id: "downdogyoga", name: "Down Dog Yoga", cat: .fitness, color: 0x3A8BE8, glyph: "DD"),
        .init(id: "drei", name: "Drei", cat: .telecom, color: 0x000000, glyph: "Dr"),
        .init(id: "dsb", name: "DSB", cat: .mobility, color: 0xB41730, glyph: "DS"),
        .init(id: "danimestore", name: "dアニメストア", cat: .streaming, color: 0xF06E3C, glyph: "dア"),
        .init(id: "edx", name: "edX", cat: .education, color: 0x02262B, glyph: "ed"),
        .init(id: "ee", name: "EE", cat: .telecom, color: 0x2E9AA4, glyph: "EE"),
        .init(id: "elmundo", name: "El Mundo", cat: .news, color: 0x1F4A78, glyph: "EM"),
        .init(id: "elpais", name: "El País", cat: .news, color: 0x000000, glyph: "EP"),
        .init(id: "elisa", name: "Elisa", cat: .telecom, color: 0x0019AF, glyph: "El"),
        .init(id: "elixia", name: "ELIXIA", cat: .fitness, color: 0x0A1E33, glyph: "EL"),
        .init(id: "ente", name: "Ente", cat: .cloud, color: 0x1DB954, glyph: "En"),
        .init(id: "everyplate", name: "EveryPlate", cat: .delivery, color: 0xF2A33A, glyph: "Ev"),
        .init(id: "f1tv", name: "F1 TV", cat: .streaming, color: 0xE10600, glyph: "FT"),
        .init(id: "fabel", name: "Fabel", cat: .audio, color: 0x6E8E52, glyph: "Fa"),
        .init(id: "fabletics", name: "Fabletics", cat: .shopping, color: 0x3E2C23, glyph: "Fa"),
        .init(id: "factor", name: "Factor_", cat: .delivery, color: 0x111111, glyph: "Fa"),
        .init(id: "fastmail", name: "Fastmail", cat: .communication, color: 0x3F6EC2, glyph: "Fa"),
        .init(id: "filmin", name: "Filmin", cat: .streaming, color: 0x0A0A0A, glyph: "Fi"),
        .init(id: "financialtimes", name: "Financial Times", cat: .news, color: 0xFCD0B1, glyph: "FT"),
        .init(id: "finary", name: "Finary", cat: .finance, color: 0xE8B87A, glyph: "Fi"),
        .init(id: "flitsmeister", name: "Flitsmeister", cat: .mobility, color: 0x1E6FE0, glyph: "Fl"),
        .init(id: "fod", name: "FOD", cat: .streaming, color: 0xE60012, glyph: "FO"),
        .init(id: "forbes", name: "Forbes", cat: .news, color: 0x000000, glyph: "Fo"),
        .init(id: "foxone", name: "FOX One", cat: .streaming, color: 0x000000, glyph: "FO"),
        .init(id: "foxtel", name: "Foxtel", cat: .streaming, color: 0xF04E37, glyph: "Fo"),
        .init(id: "free", name: "Free", cat: .telecom, color: 0xCD1E25, glyph: "Fr"),
        .init(id: "freedommobile", name: "Freedom Mobile", cat: .telecom, color: 0xF07B22, glyph: "FM"),
        .init(id: "fridayvideo", name: "friDay影音", cat: .streaming, color: 0x2D8CF0, glyph: "fr"),
        .init(id: "funimation", name: "Funimation", cat: .streaming, color: 0x410099, glyph: "Fu"),
        .init(id: "gandi", name: "Gandi", cat: .developer, color: 0x000000, glyph: "Ga"),
        .init(id: "geeni", name: "Geeni", cat: .utilities, color: 0x3FA9F5, glyph: "Ge"),
        .init(id: "geforcenow", name: "GeForce Now", cat: .gaming, color: 0x76B900, glyph: "GN"),
        .init(id: "genxyz", name: "Gen XYZ", cat: .developer, color: 0x4B2470, glyph: "GX"),
        .init(id: "goodlifefitness", name: "GoodLife Fitness", cat: .fitness, color: 0xE31B23, glyph: "GF"),
        .init(id: "greenchef", name: "Green Chef", cat: .delivery, color: 0x3F6B39, glyph: "GC"),
        .init(id: "grubhub", name: "Grubhub+", cat: .delivery, color: 0xFF8000, glyph: "Gr"),
        .init(id: "hamivideo", name: "Hami Video", cat: .streaming, color: 0x2FB34A, glyph: "HV"),
        .init(id: "hellofresh", name: "HelloFresh", cat: .delivery, color: 0x91C11E, glyph: "He"),
        .init(id: "helsinginsanomat", name: "Helsingin Sanomat", cat: .news, color: 0x000000, glyph: "HS"),
        .init(id: "hetnieuwsblad", name: "Het Nieuwsblad", cat: .news, color: 0x0B1A6E, glyph: "HN"),
        .init(id: "hey", name: "Hey", cat: .communication, color: 0x5522FA, glyph: "He"),
        .init(id: "hiltonhonors", name: "Hilton Honors", cat: .mobility, color: 0x104C97, glyph: "HH"),
        .init(id: "hln", name: "HLN", cat: .news, color: 0xE2001A, glyph: "HL"),
        .init(id: "homechef", name: "Home Chef", cat: .delivery, color: 0x43A047, glyph: "HC"),
        .init(id: "hsl", name: "HSL", cat: .mobility, color: 0x007AC9, glyph: "HS"),
        .init(id: "humblechoice", name: "Humble Choice", cat: .gaming, color: 0xCC2929, glyph: "HC"),
        .init(id: "ice", name: "Ice", cat: .telecom, color: 0xF5C400, glyph: "Ic"),
        .init(id: "iliad", name: "iliad", cat: .telecom, color: 0xD81E05, glyph: "il"),
        .init(id: "illico", name: "illico+", cat: .streaming, color: 0x1D3D3F, glyph: "il"),
        .init(id: "iltasanomat", name: "Ilta-Sanomat", cat: .news, color: 0xE2231A, glyph: "IS"),
        .init(id: "iltalehti", name: "Iltalehti", cat: .news, color: 0xE2231A, glyph: "Il"),
        .init(id: "instacartexpress", name: "Instacart Express", cat: .delivery, color: 0x0AAD0A, glyph: "IE"),
        .init(id: "ipsy", name: "Ipsy", cat: .shopping, color: 0xE58FD6, glyph: "Ip"),
        .init(id: "iqiyi", name: "iQIYI", cat: .streaming, color: 0x00CC36, glyph: "iQ"),
        .init(id: "itvx", name: "ITVX", cat: .streaming, color: 0xDEEB52, glyph: "IT"),
        .init(id: "izzi", name: "izzi", cat: .telecom, color: 0x00A0DF, glyph: "iz"),
        .init(id: "jiocinema", name: "JioCinema", cat: .streaming, color: 0xD9168C, glyph: "Ji"),
        .init(id: "jiohotstar", name: "JioHotstar", cat: .streaming, color: 0x5A3CF0, glyph: "Ji"),
        .init(id: "jitter", name: "Jitter", cat: .design, color: 0x111111, glyph: "Ji"),
        .init(id: "joox", name: "JOOX", cat: .music, color: 0x00D36B, glyph: "JO"),
        .init(id: "jottacloud", name: "Jottacloud", cat: .cloud, color: 0x7B5CE5, glyph: "Jo"),
        .init(id: "joyn", name: "Joyn+", cat: .streaming, color: 0x0F2A3D, glyph: "Jo"),
        .init(id: "jyllandsposten", name: "Jyllands-Posten", cat: .news, color: 0x000000, glyph: "JP"),
        .init(id: "kagi", name: "Kagi", cat: .productivity, color: 0xFFB319, glyph: "Ka"),
        .init(id: "kayo", name: "Kayo", cat: .streaming, color: 0x6EE07E, glyph: "Ka"),
        .init(id: "kiwico", name: "KiwiCo", cat: .education, color: 0x4CAF50, glyph: "Ki"),
        .init(id: "kkbox", name: "KKBOX", cat: .music, color: 0x09CEF6, glyph: "KK"),
        .init(id: "klimaticketo", name: "KlimaTicket Ö", cat: .mobility, color: 0x6E9FC4, glyph: "KÖ"),
        .init(id: "kpn", name: "KPN", cat: .telecom, color: 0x00C300, glyph: "KP"),
        .init(id: "lequipe", name: "L'Équipe", cat: .news, color: 0xE2231A, glyph: "L'"),
        .init(id: "lexpress", name: "L'Express", cat: .news, color: 0xE2401F, glyph: "L'"),
        .init(id: "lavanguardia", name: "La Vanguardia", cat: .news, color: 0x1A2340, glyph: "LV"),
        .init(id: "lastpass", name: "LastPass", cat: .security, color: 0xD32D27, glyph: "La"),
        .init(id: "lefigaro", name: "Le Figaro", cat: .news, color: 0x163860, glyph: "LF"),
        .init(id: "lemonde", name: "Le Monde", cat: .news, color: 0x000000, glyph: "LM"),
        .init(id: "lepoint", name: "Le Point", cat: .news, color: 0xD62B1E, glyph: "LP"),
        .init(id: "lesoir", name: "Le Soir", cat: .news, color: 0x163D7A, glyph: "LS"),
        .init(id: "leghefantacalcio", name: "Leghe Fantacalcio", cat: .gaming, color: 0x2F6BE0, glyph: "LF"),
        .init(id: "lemino", name: "Lemino", cat: .streaming, color: 0xF0457A, glyph: "Le"),
        .init(id: "lesechos", name: "Les Echos", cat: .news, color: 0xB0201E, glyph: "LE"),
        .init(id: "libby", name: "Libby", cat: .reading, color: 0x5A1F3F, glyph: "Li"),
        .init(id: "ligue1", name: "Ligue 1+", cat: .streaming, color: 0x1B4BFF, glyph: "L1"),
        .init(id: "linemusic", name: "LINE MUSIC", cat: .music, color: 0x3ECF6B, glyph: "LM"),
        .init(id: "linepremium", name: "LINE Premium", cat: .communication, color: 0x06C755, glyph: "LP"),
        .init(id: "linetv", name: "LINE TV", cat: .streaming, color: 0x00B900, glyph: "LT"),
        .init(id: "m6", name: "M6+", cat: .streaming, color: 0x000000, glyph: "M6"),
        .init(id: "magenta", name: "Magenta", cat: .telecom, color: 0xE20074, glyph: "Ma"),
        .init(id: "magentatv", name: "MagentaTV", cat: .streaming, color: 0xE20074, glyph: "Ma"),
        .init(id: "marriottbonvoy", name: "Marriott Bonvoy", cat: .mobility, color: 0x1C1C1C, glyph: "MB"),
        .init(id: "mcafee", name: "McAfee", cat: .security, color: 0xC01818, glyph: "Mc"),
        .init(id: "mediasetinfinity", name: "Mediaset Infinity", cat: .streaming, color: 0x1A1A2E, glyph: "MI"),
        .init(id: "megacable", name: "Megacable", cat: .telecom, color: 0x0F3E8C, glyph: "Me"),
        .init(id: "meowbox", name: "Meowbox", cat: .shopping, color: 0xF07A3A, glyph: "Me"),
        .init(id: "mercadolibre", name: "Mercado Libre", cat: .shopping, color: 0xFFE600, glyph: "ML"),
        .init(id: "mint", name: "Mint", cat: .telecom, color: 0xF0A63A, glyph: "Mi"),
        .init(id: "misfitsmarket", name: "Misfits Market", cat: .delivery, color: 0xEBC85A, glyph: "MM"),
        .init(id: "mobbin", name: "Mobbin", cat: .design, color: 0x000000, glyph: "Mo"),
        .init(id: "mofibo", name: "Mofibo", cat: .audio, color: 0xEE5A35, glyph: "Mo"),
        .init(id: "monarchmoney", name: "Monarch Money", cat: .finance, color: 0xFF692D, glyph: "MM"),
        .init(id: "moov", name: "MOOV", cat: .music, color: 0xDA291C, glyph: "MO"),
        .init(id: "movistar", name: "Movistar", cat: .telecom, color: 0x019DF4, glyph: "Mo"),
        .init(id: "movistarplus", name: "Movistar Plus+", cat: .streaming, color: 0x019DF4, glyph: "MP"),
        .init(id: "mtvkatsomo", name: "MTV Katsomo", cat: .streaming, color: 0xE5004B, glyph: "MK"),
        .init(id: "mullvadvpn", name: "Mullvad VPN", cat: .security, color: 0x294D73, glyph: "MV"),
        .init(id: "mynetdiary", name: "MyNetDiary", cat: .wellness, color: 0x3DAE49, glyph: "My"),
        .init(id: "mysudo", name: "MySudo", cat: .security, color: 0x2A2A72, glyph: "My"),
        .init(id: "mytvsuper", name: "myTV SUPER", cat: .streaming, color: 0xF28C00, glyph: "MS"),
        .init(id: "myvideo", name: "MyVideo", cat: .streaming, color: 0xE2231A, glyph: "My"),
        .init(id: "namecheap", name: "NameCheap", cat: .developer, color: 0xDE3723, glyph: "Na"),
        .init(id: "nationalgeographic", name: "National Geographic", cat: .streaming, color: 0xFFCE00, glyph: "NG"),
        .init(id: "navigo", name: "Navigo", cat: .mobility, color: 0x6A2C91, glyph: "Na"),
        .init(id: "nextory", name: "Nextory", cat: .audio, color: 0xF8D148, glyph: "Ne"),
        .init(id: "nhk", name: "NHK受信料", cat: .housing, color: 0x0B3B8C, glyph: "NH"),
        .init(id: "nibble", name: "Nibble", cat: .education, color: 0xFF6B4A, glyph: "Ni"),
        .init(id: "norlys", name: "Norlys", cat: .telecom, color: 0x00B0A0, glyph: "No"),
        .init(id: "norton", name: "Norton", cat: .security, color: 0xFFC700, glyph: "No"),
        .init(id: "now", name: "NOW", cat: .streaming, color: 0x000000, glyph: "NO"),
        .init(id: "nowtv", name: "Now TV", cat: .streaming, color: 0x00A651, glyph: "NT"),
        .init(id: "npoplus", name: "NPO Plus", cat: .streaming, color: 0xFF6D00, glyph: "NP"),
        .init(id: "nrc", name: "NRC", cat: .news, color: 0xE2231A, glyph: "NR"),
        .init(id: "ns", name: "NS", cat: .mobility, color: 0xFFC917, glyph: "NS"),
        .init(id: "nvpremium", name: "NV Преміум", cat: .news, color: 0xE2231A, glyph: "NП"),
        .init(id: "o2", name: "o2", cat: .telecom, color: 0x0019A5, glyph: "o2"),
        .init(id: "odido", name: "Odido", cat: .telecom, color: 0x5B2DE0, glyph: "Od"),
        .init(id: "okcupid", name: "OkCupid", cat: .dating, color: 0x0500BE, glyph: "Ok"),
        .init(id: "onstar", name: "OnStar", cat: .mobility, color: 0x0075BF, glyph: "On"),
        .init(id: "optus", name: "Optus", cat: .telecom, color: 0x01818A, glyph: "Op"),
        .init(id: "orfbeitrag", name: "ORF-Beitrag", cat: .housing, color: 0xE2001A, glyph: "OB"),
        .init(id: "pairs", name: "Pairs", cat: .dating, color: 0x2E5CFF, glyph: "Pa"),
        .init(id: "peacock", name: "Peacock", cat: .streaming, color: 0x000000, glyph: "Pe"),
        .init(id: "philo", name: "Philo", cat: .streaming, color: 0x6E3FF2, glyph: "Ph"),
        .init(id: "pixiv", name: "Pixiv", cat: .creator, color: 0x0096FA, glyph: "Pi"),
        .init(id: "playtomic", name: "Playtomic", cat: .fitness, color: 0x0F1E3D, glyph: "Pl"),
        .init(id: "plex", name: "Plex", cat: .streaming, color: 0xE5A00D, glyph: "Pl"),
        .init(id: "podimo", name: "Podimo", cat: .audio, color: 0xFF4F6E, glyph: "Po"),
        .init(id: "podme", name: "Podme", cat: .audio, color: 0x6C4CE0, glyph: "Po"),
        .init(id: "politiken", name: "Politiken", cat: .news, color: 0xC8102E, glyph: "Po"),
        .init(id: "prettylitter", name: "PrettyLitter", cat: .shopping, color: 0x6A4FD8, glyph: "Pr"),
        .init(id: "prioritypass", name: "Priority Pass", cat: .mobility, color: 0x1F1F1F, glyph: "PP"),
        .init(id: "protoncalendar", name: "Proton Calendar", cat: .productivity, color: 0x6D4AFF, glyph: "PC"),
        .init(id: "protonvpn", name: "Proton VPN", cat: .security, color: 0x6D4AFF, glyph: "PV"),
        .init(id: "protonwallet", name: "Proton Wallet", cat: .finance, color: 0x6D4AFF, glyph: "PW"),
        .init(id: "proximus", name: "Proximus", cat: .telecom, color: 0x5C2D91, glyph: "Pr"),
        .init(id: "proxyman", name: "Proxyman", cat: .developer, color: 0xF15A24, glyph: "Pr"),
        .init(id: "puregym", name: "PureGym", cat: .fitness, color: 0x00B2A9, glyph: "Pu"),
        .init(id: "quicken", name: "Quicken", cat: .finance, color: 0xD52B1E, glyph: "Qu"),
        .init(id: "raindropio", name: "Raindrop.io", cat: .productivity, color: 0x0E87FF, glyph: "RI"),
        .init(id: "rappi", name: "Rappi", cat: .delivery, color: 0xFF441F, glyph: "Ra"),
        .init(id: "redditpremium", name: "Reddit Premium", cat: .social, color: 0xFF4500, glyph: "RP"),
        .init(id: "reeder", name: "Reeder", cat: .reading, color: 0xF46F3A, glyph: "Re"),
        .init(id: "rememberthemilk", name: "Remember The Milk", cat: .productivity, color: 0x0060BF, glyph: "RT"),
        .init(id: "renttherunway", name: "Rent the Runway", cat: .shopping, color: 0x000000, glyph: "RT"),
        .init(id: "resona", name: "Resona", cat: .finance, color: 0x00A040, glyph: "Re"),
        .init(id: "robinhoodgold", name: "Robinhood Gold", cat: .finance, color: 0xCCFF00, glyph: "RG"),
        .init(id: "robloxpremium", name: "Roblox Premium", cat: .gaming, color: 0x000000, glyph: "RP"),
        .init(id: "rogers", name: "Rogers", cat: .telecom, color: 0xDA291C, glyph: "Ro"),
        .init(id: "rosettastone", name: "Rosetta Stone", cat: .education, color: 0xF0B323, glyph: "RS"),
        .init(id: "rtl", name: "RTL+", cat: .streaming, color: 0xE2001A, glyph: "RT"),
        .init(id: "rundfunkbeitrag", name: "Rundfunkbeitrag", cat: .housing, color: 0x0B3B8C, glyph: "Ru"),
        .init(id: "ruter", name: "Ruter", cat: .mobility, color: 0xE60000, glyph: "Ru"),
        .init(id: "ruutu", name: "Ruutu", cat: .streaming, color: 0x00D27A, glyph: "Ru"),
        .init(id: "samsclub", name: "Sam's Club", cat: .shopping, color: 0x0067A0, glyph: "SC"),
        .init(id: "sats", name: "SATS", cat: .fitness, color: 0x0A1E3C, glyph: "SA"),
        .init(id: "savagexfenty", name: "Savage X Fenty", cat: .shopping, color: 0x000000, glyph: "SX"),
        .init(id: "saxo", name: "Saxo", cat: .reading, color: 0x2D2D2D, glyph: "Sa"),
        .init(id: "scentbird", name: "Scentbird", cat: .shopping, color: 0x000000, glyph: "Sc"),
        .init(id: "sfr", name: "SFR", cat: .telecom, color: 0xE2001A, glyph: "SF"),
        .init(id: "showtime", name: "Showtime", cat: .streaming, color: 0xFF0000, glyph: "Sh"),
        .init(id: "siriusxm", name: "SiriusXM", cat: .music, color: 0x0000EB, glyph: "Si"),
        .init(id: "skipthedishes", name: "SkipTheDishes", cat: .delivery, color: 0xFF8000, glyph: "Sk"),
        .init(id: "sky", name: "Sky", cat: .streaming, color: 0x0072C9, glyph: "Sk"),
        .init(id: "sl", name: "SL", cat: .mobility, color: 0x0089CA, glyph: "SL"),
        .init(id: "slingtv", name: "Sling TV", cat: .streaming, color: 0x1C9EDB, glyph: "ST"),
        .init(id: "smartfit", name: "Smart Fit", cat: .fitness, color: 0xFFC800, glyph: "SF"),
        .init(id: "smartone", name: "SmarTone", cat: .telecom, color: 0xE2001A, glyph: "Sm"),
        .init(id: "snagit", name: "Snagit", cat: .utilities, color: 0x1AA14D, glyph: "Sn"),
        .init(id: "softbank", name: "SoftBank", cat: .telecom, color: 0x000000, glyph: "So"),
        .init(id: "sosh", name: "Sosh", cat: .telecom, color: 0x000000, glyph: "So"),
        .init(id: "southchinamorningpost", name: "South China Morning Post", cat: .news, color: 0x00205B, glyph: "SC"),
        .init(id: "spiegel", name: "SPIEGEL+", cat: .news, color: 0xE64415, glyph: "SP"),
        .init(id: "spocket", name: "Spocket", cat: .shopping, color: 0x6B47ED, glyph: "Sp"),
        .init(id: "sportsnet", name: "Sportsnet+", cat: .streaming, color: 0x0A2A5A, glyph: "Sp"),
        .init(id: "spothero", name: "SpotHero", cat: .mobility, color: 0xF15A24, glyph: "Sp"),
        .init(id: "stan", name: "Stan", cat: .streaming, color: 0x0072CE, glyph: "St"),
        .init(id: "starlink", name: "Starlink", cat: .telecom, color: 0x000000, glyph: "St"),
        .init(id: "starz", name: "Starz", cat: .streaming, color: 0x000000, glyph: "St"),
        .init(id: "stash", name: "Stash", cat: .finance, color: 0x4A3BFF, glyph: "St"),
        .init(id: "stitchfix", name: "Stitch Fix", cat: .shopping, color: 0x000000, glyph: "SF"),
        .init(id: "storytel", name: "Storytel", cat: .audio, color: 0xFF501A, glyph: "St"),
        .init(id: "streamz", name: "Streamz", cat: .streaming, color: 0xE6007E, glyph: "St"),
        .init(id: "svenskadagbladet", name: "Svenska Dagbladet", cat: .news, color: 0x0B2B4B, glyph: "SD"),
        .init(id: "sweettv", name: "SWEET.TV", cat: .streaming, color: 0x6B2CF5, glyph: "ST"),
        .init(id: "tmobile", name: "T-Mobile", cat: .telecom, color: 0xE20074, glyph: "TM"),
        .init(id: "t3chat", name: "T3 Chat", cat: .ai, color: 0xA23B76, glyph: "TC"),
        .init(id: "tailscale", name: "Tailscale", cat: .developer, color: 0x242424, glyph: "Ta"),
        .init(id: "talkspace", name: "Talkspace", cat: .wellness, color: 0x1A7A6E, glyph: "Ta"),
        .init(id: "tataplay", name: "Tata Play", cat: .streaming, color: 0xE10098, glyph: "TP"),
        .init(id: "telcel", name: "Telcel", cat: .telecom, color: 0x00539B, glyph: "Te"),
        .init(id: "tele2", name: "Tele2", cat: .telecom, color: 0x000000, glyph: "Te"),
        .init(id: "telekom", name: "Telekom", cat: .telecom, color: 0xE20074, glyph: "Te"),
        .init(id: "telenet", name: "Telenet", cat: .telecom, color: 0xFFC421, glyph: "Te"),
        .init(id: "telenor", name: "Telenor", cat: .telecom, color: 0x00A9E0, glyph: "Te"),
        .init(id: "telepass", name: "Telepass", cat: .mobility, color: 0xFFE600, glyph: "Te"),
        .init(id: "telia", name: "Telia", cat: .telecom, color: 0x990AE3, glyph: "Te"),
        .init(id: "telmex", name: "Telmex", cat: .telecom, color: 0x0047BB, glyph: "Te"),
        .init(id: "telstra", name: "Telstra", cat: .telecom, color: 0x0099F8, glyph: "Te"),
        .init(id: "telus", name: "TELUS", cat: .telecom, color: 0x4B286D, glyph: "TE"),
        .init(id: "teslapremiumconnectivity", name: "Tesla Premium Connectivity", cat: .mobility, color: 0xE31937, glyph: "TP"),
        .init(id: "tf1", name: "TF1+", cat: .streaming, color: 0x0A2B8C, glyph: "TF"),
        .init(id: "theage", name: "The Age", cat: .news, color: 0x0A1E3C, glyph: "TA"),
        .init(id: "theaustralian", name: "The Australian", cat: .news, color: 0x000000, glyph: "TA"),
        .init(id: "theeconomist", name: "The Economist", cat: .news, color: 0xE3120B, glyph: "TE"),
        .init(id: "thefarmersdog", name: "The Farmer's Dog", cat: .shopping, color: 0x1F3A5F, glyph: "TF"),
        .init(id: "theglobeandmail", name: "The Globe and Mail", cat: .news, color: 0xD52B1E, glyph: "TG"),
        .init(id: "theguardian", name: "The Guardian", cat: .news, color: 0x052962, glyph: "TG"),
        .init(id: "thegymgroup", name: "The Gym Group", cat: .fitness, color: 0x00B2E3, glyph: "TG"),
        .init(id: "thesydneymorningherald", name: "The Sydney Morning Herald", cat: .news, color: 0x0A1E3C, glyph: "TS"),
        .init(id: "thetelegraph", name: "The Telegraph", cat: .news, color: 0x000000, glyph: "TT"),
        .init(id: "thetimes", name: "The Times", cat: .news, color: 0x000000, glyph: "TT"),
        .init(id: "thewashingtonpost", name: "The Washington Post", cat: .news, color: 0x000000, glyph: "TW"),
        .init(id: "three", name: "Three", cat: .telecom, color: 0x000000, glyph: "Th"),
        .init(id: "tim", name: "TIM", cat: .telecom, color: 0x003A8C, glyph: "TI"),
        .init(id: "timemagazine", name: "Time Magazine", cat: .news, color: 0xE90606, glyph: "TM"),
        .init(id: "timvision", name: "TIMVISION", cat: .streaming, color: 0x003A8C, glyph: "TI"),
        .init(id: "tntsports", name: "TNT Sports", cat: .streaming, color: 0x000000, glyph: "TS"),
        .init(id: "totalplay", name: "Totalplay", cat: .telecom, color: 0x00A3E0, glyph: "To"),
        .init(id: "tre", name: "Tre", cat: .telecom, color: 0xF26B21, glyph: "Tr"),
        .init(id: "tsn", name: "TSN", cat: .streaming, color: 0xD52B1E, glyph: "TS"),
        .init(id: "turo", name: "Turo", cat: .mobility, color: 0x593CFB, glyph: "Tu"),
        .init(id: "tv2play", name: "TV 2 Play", cat: .streaming, color: 0x1B4FD8, glyph: "T2"),
        .init(id: "tv2playnorge", name: "TV 2 Play Norge", cat: .streaming, color: 0xE2231A, glyph: "T2"),
        .init(id: "tv4play", name: "TV4 Play", cat: .streaming, color: 0xE2231A, glyph: "TP"),
        .init(id: "unext", name: "U-NEXT", cat: .streaming, color: 0x000000, glyph: "UN"),
        .init(id: "ubereats", name: "Uber Eats", cat: .delivery, color: 0x06C167, glyph: "UE"),
        .init(id: "udemy", name: "Udemy", cat: .education, color: 0xA435F0, glyph: "Ud"),
        .init(id: "unitedmileageplus", name: "United MileagePlus", cat: .mobility, color: 0x005DAA, glyph: "UM"),
        .init(id: "urbansportsclub", name: "Urban Sports Club", cat: .fitness, color: 0x1D1D1B, glyph: "US"),
        .init(id: "verizon", name: "Verizon", cat: .telecom, color: 0xEE0000, glyph: "Ve"),
        .init(id: "vg", name: "VG+", cat: .news, color: 0xE2231A, glyph: "VG"),
        .init(id: "viaplay", name: "Viaplay", cat: .streaming, color: 0x1A0B3D, glyph: "Vi"),
        .init(id: "videoland", name: "Videoland", cat: .streaming, color: 0xE2001A, glyph: "Vi"),
        .init(id: "videotron", name: "Vidéotron", cat: .telecom, color: 0xFFD200, glyph: "Vi"),
        .init(id: "virginmedia", name: "Virgin Media", cat: .telecom, color: 0xE10A0A, glyph: "VM"),
        .init(id: "viu", name: "Viu", cat: .streaming, color: 0xFFBF00, glyph: "Vi"),
        .init(id: "vix", name: "ViX", cat: .streaming, color: 0xFF5A00, glyph: "Vi"),
        .init(id: "vtmgo", name: "VTM GO", cat: .streaming, color: 0xE2231A, glyph: "VG"),
        .init(id: "wealthfront", name: "Wealthfront", cat: .finance, color: 0x4840BB, glyph: "We"),
        .init(id: "windtre", name: "WINDTRE", cat: .telecom, color: 0xFF6600, glyph: "WI"),
        .init(id: "wired", name: "Wired", cat: .news, color: 0x000000, glyph: "Wi"),
        .init(id: "wow", name: "WOW", cat: .telecom, color: 0x6E3FF2, glyph: "WO"),
        .init(id: "xfinity", name: "Xfinity", cat: .telecom, color: 0x000000, glyph: "Xf"),
        .init(id: "yousee", name: "YouSee", cat: .telecom, color: 0x00A1E0, glyph: "Yo"),
        .init(id: "zee5", name: "Zee5", cat: .streaming, color: 0x8230C6, glyph: "Ze"),
        .init(id: "ziggo", name: "Ziggo", cat: .telecom, color: 0xF48C00, glyph: "Zi"),
        .init(id: "zipcar", name: "Zipcar", cat: .mobility, color: 0x5A9E30, glyph: "Zi"),
        .init(id: "abuk", name: "Абук", cat: .audio, color: 0xF28C28, glyph: "Аб"),
        .init(id: "niconico", name: "ニコニコプレミアム", cat: .streaming, color: 0x252525, glyph: "ニコ"),
        .init(id: "chinamobilehk", name: "中國移動香港", cat: .telecom, color: 0x00A0E9, glyph: "中國"),
        .init(id: "chunghwa", name: "中華電信", cat: .telecom, color: 0x0A4DA2, glyph: "中華"),
        .init(id: "taiwanmobile", name: "台灣大哥大", cat: .telecom, color: 0xF07800, glyph: "台灣"),
        .init(id: "jumpplus", name: "少年ジャンプ+", cat: .reading, color: 0xE2231A, glyph: "少年"),
        .init(id: "nikkei", name: "日経電子版", cat: .news, color: 0x0A2A5A, glyph: "日経"),
        .init(id: "rakutenmobile", name: "楽天モバイル", cat: .telecom, color: 0xBF0000, glyph: "楽天"),
        .init(id: "fetnet", name: "遠傳電信", cat: .telecom, color: 0xE60012, glyph: "遠傳"),
        .init(id: "voxa", name: "Voxa", cat: .music, color: 0xE03A3A, glyph: "Vo"),
        .init(id: "antenaplay", name: "AntenaPLAY", cat: .streaming, color: 0xD7262E, glyph: "An"),
        .init(id: "skyshowtime", name: "SkyShowtime", cat: .streaming, color: 0x5A2D91, glyph: "Sk"),
        .init(id: "worldclass", name: "World Class", cat: .fitness, color: 0xD7262E, glyph: "WC"),
        .init(id: "rovinieta", name: "Rovinietă", cat: .mobility, color: 0x2B6CB0, glyph: "Ro"),
        .init(id: "emaggenius", name: "eMAG Genius", cat: .shopping, color: 0xE5332A, glyph: "EG"),
        .init(id: "kyivstartv", name: "Kyivstar TV", cat: .streaming, color: 0xC5E84A, glyph: "KT"),
        .init(id: "onlyfans", name: "OnlyFans", cat: .creator, color: 0x00AFF0, glyph: "OF"),
    ]

    static let byID: [String: ServiceInfo] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    static var popular: [ServiceInfo] { all.filter(\.popular) }

    /// Поиск без учёта регистра по названию и другим именам.
    static func search(_ q: String) -> [ServiceInfo] {
        let s = q.trimmingCharacters(in: .whitespaces).lowercased()
        guard !s.isEmpty else { return all }
        return all.filter { $0.name.lowercased().contains(s) || $0.aliases.contains { $0.lowercased().contains(s) } }
            .sorted { a, b in
                let ap = a.name.lowercased().hasPrefix(s), bp = b.name.lowercased().hasPrefix(s)
                return ap != bp ? ap : a.name < b.name
            }
    }

    /// Узнать сервис по тексту из импорта: «Netflix Premium», «YOUTUBE» и т.п.
    static func match(_ text: String) -> ServiceInfo? {
        let s = text.lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "+" }
        guard s.count >= 2 else { return nil }
        // Сначала точные совпадения, затем самые длинные вхождения — чтобы «YouTube Music» не стал «YouTube».
        let names: [(String, ServiceInfo)] = all.flatMap { i in ([i.name] + i.aliases).map { ($0.lowercased(), i) } }
        if let exact = names.first(where: { $0.0 == s }) { return exact.1 }
        return names.filter { $0.0.count >= 3 && s.contains($0.0) }.max { $0.0.count < $1.0.count }?.1
    }

    static func grouped() -> [(SubCat, [ServiceInfo])] {
        SubCat.allCases.compactMap { c in
            let items = all.filter { $0.cat == c }.sorted { $0.name < $1.name }
            return items.isEmpty ? nil : (c, items)
        }
    }
}
