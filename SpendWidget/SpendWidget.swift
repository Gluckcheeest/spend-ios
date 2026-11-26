import AppIntents
import SwiftUI
import WidgetKit

@main
struct SpendWidgetBundle: WidgetBundle {
    var body: some Widget {
        SummaryWidget()
        QuickAddWidget()
    }
}

// MARK: - Данные

struct SpendEntry: TimelineEntry {
    let date: Date
    let today: Double
    let month: Double
    let currency: String
    let top: [ExpenseCategory]

    static func current() -> SpendEntry {
        let list = SharedStore.load()
        let monthList = Stats.month(list)
        return SpendEntry(
            date: Date(),
            today: Stats.today(list),
            month: Stats.monthTotal(list),
            currency: SharedStore.currency,
            top: Stats.byCategory(monthList).prefix(3).map { $0.category }
        )
    }

    static let sample = SpendEntry(date: Date(), today: 86.5, month: 2340, currency: "RON", top: [.food, .cafe, .transport])
}

struct SpendProvider: TimelineProvider {
    func placeholder(in context: Context) -> SpendEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (SpendEntry) -> Void) {
        completion(context.isPreview ? .sample : .current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SpendEntry>) -> Void) {
        // обновляем в полночь, чтобы «сегодня» обнулилось
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        completion(Timeline(entries: [.current()], policy: .after(midnight)))
    }
}

// MARK: - Виджет «Итоги» (домашний экран + экран блокировки)

struct SummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendSummary", provider: SpendProvider()) { entry in
            SummaryView(entry: entry)
                .containerBackground(for: .widget) { Palette.bg }
                .widgetURL(URL(string: "spend://add"))
        }
        .configurationDisplayName("Траты")
        .description("Сколько потрачено сегодня и за месяц.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct SummaryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SpendEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("Сегодня \(Money.short(entry.today)) \(entry.currency)")

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(Money.short(entry.today)).font(.headline).minimumScaleFactor(0.5)
                    Text(entry.currency).font(.system(size: 9))
                }
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("Сегодня").font(.caption2)
                Text(Money.format(entry.today, entry.currency)).font(.headline).minimumScaleFactor(0.6)
                Text("Месяц: \(Money.short(entry.month))").font(.caption2)
            }

        case .systemMedium:
            HStack(spacing: 16) {
                totals
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(entry.top, id: \.self) { c in
                        Text("\(c.emoji) \(c.title)").font(.caption).foregroundStyle(.white).lineLimit(1)
                    }
                }
            }

        default:
            totals
        }
    }

    private var totals: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("СЕГОДНЯ").font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
            Text(Money.short(entry.today))
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(entry.currency).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
            Spacer(minLength: 0)
            Text("Месяц: \(Money.short(entry.month))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Виджет «Быстрые траты» (интерактивные кнопки, iOS 17+)

struct QuickItem: Identifiable {
    let title: String
    let amount: Double
    let category: ExpenseCategory
    var id: String { title }
}

private let quickItems: [QuickItem] = [
    QuickItem(title: "Кофе", amount: 15, category: .cafe),
    QuickItem(title: "Bolt", amount: 25, category: .transport),
    QuickItem(title: "Продукты", amount: 100, category: .food),
    QuickItem(title: "Пиво", amount: 20, category: .cafe),
]

struct QuickAddWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendQuickAdd", provider: SpendProvider()) { entry in
            QuickAddView(entry: entry)
                .containerBackground(for: .widget) { Palette.bg }
        }
        .configurationDisplayName("Быстрые траты")
        .description("Добавляй частые траты одним нажатием.")
        .supportedFamilies([.systemMedium])
    }
}

struct QuickAddView: View {
    let entry: SpendEntry
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Сегодня").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                Spacer()
                Text(Money.format(entry.today, entry.currency))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(quickItems) { item in
                    Button(intent: AddExpenseIntent(amount: item.amount, category: item.category, note: item.title)) {
                        HStack(spacing: 6) {
                            Text(item.category.emoji)
                            Text(item.title).lineLimit(1)
                            Spacer(minLength: 0)
                            Text(Money.short(item.amount)).foregroundStyle(Palette.accent)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
