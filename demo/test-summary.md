# Результаты проверки

**Дата и время:** 2026-12-18, 18:37 (Europe/Moscow)
**Проверяемая версия:** приложение 1.0, базовый коммит `dab21ea` + изменения в рабочем дереве
**Среда:** macOS 26.5.2, Xcode 26.0 (build 17A324)
**Симулятор:** iPhone 17, iOS 26.0.1, UDID `B77CBAD4-877B-4881-8046-149D201BBE94`
**Test target:** `FreelanceTrackerTests`
**Тестовый файл:** `FreelanceTracker/FreelanceTrackerTests/TimeReportServiceTests.swift`

## Автоматические тесты

Команда запуска из корня репозитория:

```bash
xcodebuild test \
  -project FreelanceTracker/FreelanceTracker.xcodeproj \
  -scheme FreelanceTracker \
  -destination 'platform=iOS Simulator,id=B77CBAD4-877B-4881-8046-149D201BBE94'
```

**Фактический результат:** `** TEST SUCCEEDED **`. Выполнено **5 тестов, 0 failures, 0 unexpected**; время выполнения набора — 0,016 секунды.

| Тест                                                           | Проверяемое правило                                                                        | Результат |
| ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ | ------------------ |
| `testTotalTimeClipsEntryToRequestedPeriod`                       | Обрезка записи по границам запрошенного периода                    | Passed             |
| `testActiveEntryIsMeasuredUpToInjectedNow`                       | Учёт активной записи до переданного `now`                                   | Passed             |
| `testProjectTotalAggregatesAllTasksAndSkipsEntriesOutsidePeriod` | Агрегация по всем задачам и исключение записей вне периода | Passed             |
| `testPerTaskBreakdownSortsByDurationAndOmitsEmptyTasks`          | Сортировка разбивки и исключение задач без времени               | Passed             |
| `testEntriesTouchingHalfOpenPeriodBoundariesDoNotContribute`     | Период `[from, to)`: касание границы не добавляет длительность  | Passed             |

Для повторного запуска по имени устройства также можно использовать `-destination 'platform=iOS Simulator,name=iPhone 17,OS=latest'`.

## Дополнительные проверки

| Проверка                                                                            | Результат                                                                                            |
| ------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| `plutil -lint FreelanceTracker/FreelanceTracker.xcodeproj/project.pbxproj`                | OK                                                                                                            |
| `xmllint --noout .../xcshareddata/xcschemes/FreelanceTracker.xcscheme`                    | OK                                                                                                            |
| `xcodebuild -project FreelanceTracker/FreelanceTracker.xcodeproj -list`                   | Xcode распознаёт `FreelanceTracker`, `FreelanceTrackerTests` и схему `FreelanceTracker` |
| `xcrun swiftc -parse FreelanceTracker/FreelanceTrackerTests/TimeReportServiceTests.swift` | Синтаксис файла тестов корректен                                                 |
| `git diff --check`                                                                        | Ошибки форматирования diff отсутствуют                                         |
