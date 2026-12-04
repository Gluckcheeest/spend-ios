# Spend iOS

- Перед любой работой над интерфейсом прочитай `DESIGN.md`.
- Mac нет: сборка в GitHub Actions (`Build` — на push, `Screens` — только вручную). Правки собирай в одну сборку.
- Строки только через `Shared/Localizable.xcstrings` (ключи русские; en, es, fr, kk, uk, ro). Проверка: `python3 scripts/check_strings.py`.
- Новые поля `AppSettings` добавляй в терпимый декодер; новые поля моделей — Optional.
- В код, документы и демо-данные не попадают личные данные владельца.
