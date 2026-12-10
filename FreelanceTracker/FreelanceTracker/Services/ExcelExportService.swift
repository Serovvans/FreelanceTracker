import Foundation

/// Экспорт задач и учёта времени проекта в Excel (.xlsx) для бухгалтерии.
/// Файл собирается вручную (минимальный OOXML + ZIP без сжатия) — без сторонних зависимостей.
enum ExcelExportService {

    // MARK: - Публичный интерфейс

    /// Собрать книгу с листами «Сводка», «Задачи», «Время» и записать во временный файл.
    static func exportProject(_ project: Project, now: Date = Date()) throws -> URL {
        let summaryRows: [[Cell]] = summarySheet(project, now: now)
        let taskRows: [[Cell]] = tasksSheet(project, now: now)
        let timeRows: [[Cell]] = timeSheet(project, now: now)

        let sheets: [Sheet] = [
            Sheet(name: "Сводка", rows: summaryRows),
            Sheet(name: "Задачи", rows: taskRows),
            Sheet(name: "Время", rows: timeRows)
        ]
        let data = WorkbookWriter().makeWorkbook(sheets: sheets)

        let stamp = DateFormatter.backupStamp.string(from: now)
        let safeName = project.name.isEmpty ? "project" : project.name
            .replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Отчёт \(safeName) \(stamp).xlsx")
        try data.write(to: url)
        return url
    }

    // MARK: - Листы

    struct Cell {
        enum Content {
            case text(String)
            case number(Double)
        }
        let content: Content
    }

    struct Sheet {
        let name: String
        let rows: [[Cell]]
    }

    private static func summarySheet(_ project: Project, now: Date) -> [[Cell]] {
        let totalSeconds = TimeReportService.totalTime(project: project, now: now)
        let hours = totalSeconds / 3600
        var rows: [[Cell]] = [
            [Cell(content: .text("Показатель")), Cell(content: .text("Значение"))],
            [Cell(content: .text("Проект")), Cell(content: .text(project.name))],
            [Cell(content: .text("Заказчик")), Cell(content: .text(project.clientName ?? "—"))],
            [Cell(content: .text("Статус")), Cell(content: .text(project.status.title))]
        ]
        if let rate = project.ratePerHour {
            rows.append([Cell(content: .text("Ставка в час")), Cell(content: .number(NSDecimalNumber(decimal: rate).doubleValue))])
        }
        rows.append([Cell(content: .text("Валюта")), Cell(content: .text(project.currency))])
        rows.append([Cell(content: .text("Всего часов")), Cell(content: .number(rounded2(hours)))])
        if let rate = project.ratePerHour {
            let amount = NSDecimalNumber(decimal: rate).doubleValue * hours
            rows.append([Cell(content: .text("Итого по ставке")), Cell(content: .number(rounded2(amount)))])
        }
        rows.append([Cell(content: .text("Дата выгрузки")), Cell(content: .text(formatDateTime(now)))])
        return rows
    }

    private static func tasksSheet(_ project: Project, now: Date) -> [[Cell]] {
        let hasRate = project.ratePerHour != nil
        let rate = NSDecimalNumber(decimal: project.ratePerHour ?? 0).doubleValue
        var header = ["Задача", "Статус", "Приоритет", "Дедлайн", "Часы"]
        if hasRate { header.append("Сумма") }
        var rows: [[Cell]] = [header.map { Cell(content: .text($0)) }]

        for task in project.tasks.sorted(by: { $0.createdAt < $1.createdAt }) {
            let seconds = TimeReportService.totalTime(task: task, now: now)
            let hours = seconds / 3600
            var cells: [Cell] = [
                Cell(content: .text(task.title)),
                Cell(content: .text(task.isDone ? "Выполнена" : "Активная")),
                Cell(content: .text(task.priority.title)),
                Cell(content: .text(task.dueDate.map { formatDate($0) } ?? "—")),
                Cell(content: .number(rounded2(hours)))
            ]
            if hasRate {
                cells.append(Cell(content: .number(rounded2(hours * rate))))
            }
            rows.append(cells)
        }
        return rows
    }

    private static func timeSheet(_ project: Project, now: Date) -> [[Cell]] {
        var rows: [[Cell]] = [["Дата", "Задача", "Начало", "Конец", "Часы", "Источник", "Комментарий"]
            .map { Cell(content: .text($0)) }]
        let entries = project.timeEntries.sorted { $0.start < $1.start }
        for entry in entries {
            let seconds = TimeReportService.clippedDuration(of: entry, from: nil, to: nil, now: now)
            rows.append([
                Cell(content: .text(formatDate(entry.start))),
                Cell(content: .text(entry.task?.title ?? "Без задачи")),
                Cell(content: .text(formatDateTime(entry.start))),
                Cell(content: .text(entry.end.map { formatDateTime($0) } ?? "идёт")),
                Cell(content: .number(rounded2(seconds / 3600))),
                Cell(content: .text(entry.source.title)),
                Cell(content: .text(entry.comment ?? ""))
            ])
        }
        return rows
    }

    private static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter.string(from: date)
    }

    private static func rounded2(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }
}

// MARK: - Сборка workbook

/// Генерация минимального валидного .xlsx: Content_Types, rels, workbook, листы.
/// Строки — inlineStr, числа — number; styles не используются.
private struct WorkbookWriter {

    func makeWorkbook(sheets: [ExcelExportService.Sheet]) -> Data {
        var entries: [ZipWriter.Entry] = []
        entries.append(ZipWriter.Entry(name: "[Content_Types].xml", data: contentTypes(sheetCount: sheets.count)))
        entries.append(ZipWriter.Entry(name: "_rels/.rels", data: rootRels()))
        entries.append(ZipWriter.Entry(name: "xl/workbook.xml", data: workbook(sheets: sheets)))
        entries.append(ZipWriter.Entry(name: "xl/_rels/workbook.xml.rels", data: workbookRels(sheetCount: sheets.count)))
        for (index, sheet) in sheets.enumerated() {
            entries.append(ZipWriter.Entry(
                name: "xl/worksheets/sheet\(index + 1).xml",
                data: worksheet(sheet)
            ))
        }
        return ZipWriter().zip(entries: entries)
    }

    private func contentTypes(sheetCount: Int) -> Data {
        var overrides = (1...sheetCount).map {
            "<Override PartName=\"/xl/worksheets/sheet\($0).xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
        }.joined()
        overrides += "<Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>\(overrides)</Types>
        """
        return Data(xml.utf8)
    }

    private func rootRels() -> Data {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>
        """
        return Data(xml.utf8)
    }

    private func workbook(sheets: [ExcelExportService.Sheet]) -> Data {
        let sheetTags = sheets.enumerated().map { index, sheet in
            "<sheet name=\"\(xmlEscaped(sheet.name))\" sheetId=\"\(index + 1)\" r:id=\"rId\(index + 1)\"/>"
        }.joined()
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>\(sheetTags)</sheets></workbook>
        """
        return Data(xml.utf8)
    }

    private func workbookRels(sheetCount: Int) -> Data {
        let rels = (1...sheetCount).map {
            "<Relationship Id=\"rId\($0)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet\($0).xml\"/>"
        }.joined()
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\(rels)</Relationships>
        """
        return Data(xml.utf8)
    }

    private func worksheet(_ sheet: ExcelExportService.Sheet) -> Data {
        var rowsXML = ""
        for (rowIndex, row) in sheet.rows.enumerated() {
            let cellsXML = row.enumerated().map { columnIndex, cell -> String in
                let reference = "\(columnLetter(columnIndex))\(rowIndex + 1)"
                switch cell.content {
                case .text(let string):
                    return "<c r=\"\(reference)\" t=\"inlineStr\"><is><t>\(xmlEscaped(string))</t></is></c>"
                case .number(let value):
                    return "<c r=\"\(reference)\"><v>\(value)</v></c>"
                }
            }.joined()
            rowsXML += "<row r=\"\(rowIndex + 1)\">\(cellsXML)</row>"
        }
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>\(rowsXML)</sheetData></worksheet>
        """
        return Data(xml.utf8)
    }

    private func columnLetter(_ index: Int) -> String {
        var value = index + 1
        var letters = ""
        while value > 0 {
            let remainder = (value - 1) % 26
            letters = String(UnicodeScalar(65 + remainder)!) + letters
            value = (value - 1) / 26
        }
        return letters
    }

    private func xmlEscaped(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

// MARK: - ZIP (stored, без сжатия)

/// Минимальный ZIP-архиватор: local file headers + central directory + EOCD.
private struct ZipWriter {

    struct Entry {
        let name: String
        let data: Data
    }

    func zip(entries: [Entry]) -> Data {
        var archive = Data()
        var centralDirectory = Data()

        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let crc = CRC32.checksum(of: entry.data)
            let offset = UInt32(archive.count)

            // Local file header
            archive.append(fixed32(0x04034b50))
            archive.append(fixed16(20))                     // version needed
            archive.append(fixed16(0))                      // flags
            archive.append(fixed16(0))                      // method: stored
            archive.append(fixed16(0))                      // mod time
            archive.append(fixed16(0))                      // mod date
            archive.append(fixed32(crc))
            archive.append(fixed32(UInt32(entry.data.count)))
            archive.append(fixed32(UInt32(entry.data.count)))
            archive.append(fixed16(UInt16(nameData.count)))
            archive.append(fixed16(0))                      // extra length
            archive.append(nameData)
            archive.append(entry.data)

            // Central directory entry
            centralDirectory.append(fixed32(0x02014b50))
            centralDirectory.append(fixed16(20))            // version made by
            centralDirectory.append(fixed16(20))            // version needed
            centralDirectory.append(fixed16(0))             // flags
            centralDirectory.append(fixed16(0))             // method
            centralDirectory.append(fixed16(0))             // mod time
            centralDirectory.append(fixed16(0))             // mod date
            centralDirectory.append(fixed32(crc))
            centralDirectory.append(fixed32(UInt32(entry.data.count)))
            centralDirectory.append(fixed32(UInt32(entry.data.count)))
            centralDirectory.append(fixed16(UInt16(nameData.count)))
            centralDirectory.append(fixed16(0))             // extra length
            centralDirectory.append(fixed16(0))             // comment length
            centralDirectory.append(fixed16(0))             // disk number
            centralDirectory.append(fixed16(0))             // internal attributes
            centralDirectory.append(fixed32(0))             // external attributes
            centralDirectory.append(fixed32(offset))
            centralDirectory.append(nameData)
        }

        let centralOffset = UInt32(archive.count)
        archive.append(centralDirectory)

        // End of central directory
        archive.append(fixed32(0x06054b50))
        archive.append(fixed16(0))                          // disk number
        archive.append(fixed16(0))                          // central dir disk
        archive.append(fixed16(UInt16(entries.count)))
        archive.append(fixed16(UInt16(entries.count)))
        archive.append(fixed32(UInt32(centralDirectory.count)))
        archive.append(fixed32(centralOffset))
        archive.append(fixed16(0))                          // comment length

        return archive
    }

    private func fixed16(_ value: UInt16) -> Data {
        var little = value.littleEndian
        return Data(bytes: &little, count: 2)
    }

    private func fixed32(_ value: UInt32) -> Data {
        var little = value.littleEndian
        return Data(bytes: &little, count: 4)
    }
}

// MARK: - CRC32

private enum CRC32 {
    private static let table: [UInt32] = {
        (0...255).map { index -> UInt32 in
            var crc = UInt32(index)
            for _ in 0..<8 {
                crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1
            }
            return crc
        }
    }()

    static func checksum(of data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFFFFFF
    }
}
