# Freelance Project Tracker

iOS-приложение для самозанятых: трекер проектов с задачами, таймером, учётом оплат и документов.

- **Платформа:** iOS 17+, Swift, SwiftUI, Xcode
- **Документация:** [docs/technical-specification.md](docs/technical-specification.md)
- **Распределение задач:** [docs/task-distribution.md](docs/task-distribution.md)
- **Xcode-проект:** [FreelanceTracker/FreelanceTracker.xcodeproj](FreelanceTracker/FreelanceTracker.xcodeproj) (схема `FreelanceTracker`, bundle id `com.serov.FreelanceTracker`)

## Архитектура

SwiftUI + SwiftData, MVVM с сервисным слоем, без сторонних зависимостей.

```
FreelanceTracker/FreelanceTracker/
├── FreelanceTrackerApp.swift   # точка входа: ModelContainer + environment-сервисы
├── ContentView.swift           # корневой TabView + панель активного таймера
├── Models/                     # @Model-сущности: Project, ProjectTask, TimeEntry, Payment, DocumentItem
├── Services/
│   ├── TimerService.swift      # таймер на задаче: start/pause/resume/stop, восстановление после перезапуска
│   ├── TimeReportService.swift # агрегация времени за период (общий интерфейс для отчётов и статистики)
│   ├── BackupService.swift     # экспорт/импорт всех данных в JSON
│   ├── ExcelExportService.swift# выгрузка задач и времени проекта в Excel (.xlsx) для бухгалтерии
│   ├── AttachmentsStore.swift  # хранение файлов (чеки, документы) в Documents/Attachments
│   └── AppSettings.swift       # настройки (UserDefaults): валюта, напоминание о таймере
├── Shared/Formatting.swift     # форматирование времени/денег, палитра проектов, Color(hex:)
└── Features/                   # экраны по модулям: Projects, Tasks, Timer, ManualTime, Settings,
                                # Reports (отчёты по времени), Payments, Documents, Statistics
```

Ключевые решения:

- Таймер привязан к конкретной задаче (`TimeEntry.task` обязателен); одновременно активен один таймер. Пауза закрывает текущую `TimeEntry`, продолжение создаёт новую — история не мутирует.
- Активная запись (`end == nil`) восстанавливается после перезапуска приложения, время не теряется.
- Итог за период по проекту — сумма всех `TimeEntry` по всем задачам с обрезкой по границам периода (`TimeReportService`).
- Реализованы все разделы: отчёты по времени, оплаты и чеки, документы, статистика (вкладки без заглушек).

## Сборка

Открыть `FreelanceTracker/FreelanceTracker.xcodeproj` в Xcode и запустить схему `FreelanceTracker` на симуляторе iOS 17+. Сторонние зависимости не нужны.

## Workflow

- Разработка ведётся в ветках, готовые изменения сливаются в `main`.
- `.ios-build/` (артефакты сборки) и `artifacts/` (скриншоты проверки) не коммитятся.
