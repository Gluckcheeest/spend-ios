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
        .init(id: "synthesia", name: "Synthesia", cat: .ai, color: 0x2563EB, glyph: "Sy"),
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
        .init(id: "cleanshot", name: "CleanShot X", cat: .design, color: 0x3B82F6, glyph: "camera.viewfinder", aliases: ["CleanShot"]),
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
        .init(id: "dailyburn", name: "Daily Burn", cat: .fitness, color: 0xF97316, glyph: "flame.fill"),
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
