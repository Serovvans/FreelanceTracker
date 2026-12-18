import XCTest
@testable import FreelanceTracker

final class TimeReportServiceTests: XCTestCase {
    private let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testTotalTimeClipsEntryToRequestedPeriod() {
        let project = Project(name: "Демо-проект")
        let entry = makeEntry(startHour: 0, endHour: 4)
        project.timeEntries = [entry]

        let duration = TimeReportService.totalTime(
            project: project,
            from: date(hour: 1),
            to: date(hour: 3),
            now: date(hour: 10)
        )

        XCTAssertEqual(duration, 7_200, accuracy: 0.001)
    }

    func testActiveEntryIsMeasuredUpToInjectedNow() {
        let project = Project(name: "Демо-проект")
        let entry = TimeEntry(
            start: referenceDate,
            end: nil,
            source: .timer
        )
        project.timeEntries = [entry]

        let duration = TimeReportService.totalTime(
            project: project,
            now: referenceDate.addingTimeInterval(45 * 60)
        )

        XCTAssertEqual(duration, 2_700, accuracy: 0.001)
    }

    func testProjectTotalAggregatesAllTasksAndSkipsEntriesOutsidePeriod() {
        let project = Project(name: "Демо-проект")
        let firstTask = ProjectTask(title: "Первая задача")
        let secondTask = ProjectTask(title: "Вторая задача")
        let firstEntry = makeEntry(startHour: 0, endHour: 1)
        let secondEntry = makeEntry(startHour: 1, endHour: 1.5)
        let outsideEntry = makeEntry(startHour: 10, endHour: 11)

        project.tasks = [firstTask, secondTask]
        project.timeEntries = [firstEntry, secondEntry, outsideEntry]
        firstTask.timeEntries = [firstEntry]
        secondTask.timeEntries = [secondEntry]

        let projectDuration = TimeReportService.totalTime(
            project: project,
            from: date(hour: 0),
            to: date(hour: 2),
            now: date(hour: 12)
        )
        let secondTaskDuration = TimeReportService.totalTime(
            task: secondTask,
            from: date(hour: 0),
            to: date(hour: 2),
            now: date(hour: 12)
        )

        XCTAssertEqual(projectDuration, 5_400, accuracy: 0.001)
        XCTAssertEqual(secondTaskDuration, 1_800, accuracy: 0.001)
    }

    func testPerTaskBreakdownSortsByDurationAndOmitsEmptyTasks() {
        let project = Project(name: "Демо-проект")
        let shortTask = ProjectTask(title: "Короткая задача")
        let longTask = ProjectTask(title: "Длинная задача")
        let emptyTask = ProjectTask(title: "Задача без времени")
        let shortEntry = makeEntry(startHour: 0, endHour: 0.5)
        let longEntry = makeEntry(startHour: 0, endHour: 1)

        project.tasks = [shortTask, longTask, emptyTask]
        project.timeEntries = [shortEntry, longEntry]
        shortTask.timeEntries = [shortEntry]
        longTask.timeEntries = [longEntry]

        let breakdown = TimeReportService.perTaskBreakdown(
            project: project,
            now: date(hour: 2)
        )

        XCTAssertEqual(breakdown.map(\.task.id), [longTask.id, shortTask.id])
        XCTAssertEqual(breakdown.map(\.duration), [3_600, 1_800])
    }

    func testEntriesTouchingHalfOpenPeriodBoundariesDoNotContribute() {
        let project = Project(name: "Демо-проект")
        let endingAtStart = makeEntry(startHour: 0, endHour: 1)
        let startingAtEnd = makeEntry(startHour: 3, endHour: 4)
        project.timeEntries = [endingAtStart, startingAtEnd]

        let duration = TimeReportService.totalTime(
            project: project,
            from: date(hour: 1),
            to: date(hour: 3),
            now: date(hour: 5)
        )

        XCTAssertEqual(duration, 0, accuracy: 0.001)
    }

    private func makeEntry(startHour: Double, endHour: Double) -> TimeEntry {
        TimeEntry(
            start: date(hour: startHour),
            end: date(hour: endHour),
            source: .manual
        )
    }

    private func date(hour: Double) -> Date {
        referenceDate.addingTimeInterval(hour * 3_600)
    }
}
