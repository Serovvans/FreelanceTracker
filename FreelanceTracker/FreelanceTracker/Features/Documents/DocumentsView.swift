import SwiftUI
import SwiftData
import PhotosUI
import QuickLook
import UIKit
import UniformTypeIdentifiers

/// Список документов: по проекту или общий («все документы»).
/// Импорт из Files и фототеки, просмотр через QuickLook, поиск по имени и тегам, фильтр по типу.
struct DocumentsView: View {
    @Environment(\.modelContext) private var context

    /// Если задан — документы конкретного проекта, иначе все.
    var project: Project? = nil

    @Query(sort: \DocumentItem.addedAt, order: .reverse) private var allDocuments: [DocumentItem]

    @State private var searchText = ""
    @State private var kindFilter: DocumentKind? = nil
    @State private var showingFileImporter = false
    @State private var photoItem: PhotosPickerItem? = nil
    @State private var editingDocument: DocumentItem? = nil
    @State private var previewURL: URL? = nil
    @State private var importError: String? = nil

    private var documents: [DocumentItem] {
        var result = allDocuments
        if let project {
            result = result.filter { $0.project?.id == project.id }
        }
        if let kindFilter {
            result = result.filter { $0.kind == kindFilter }
        }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            result = result.filter { document in
                document.title.localizedCaseInsensitiveContains(query) ||
                document.tags.contains { $0.localizedCaseInsensitiveContains(query) }
            }
        }
        return result
    }

    var body: some View {
        Group {
            if allDocuments.isEmpty && project == nil {
                ContentUnavailableView {
                    Label("Нет документов", systemImage: "doc.text")
                } description: {
                    Text("Добавьте договоры, акты и спецификации через «+» — файлы хранятся локально в приложении.")
                }
            } else {
                List {
                    ForEach(documents) { document in
                        DocumentRow(document: document)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if let url = AttachmentsStore.absoluteURL(for: document.filePath) {
                                    previewURL = url
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    delete(document)
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                            .contextMenu {
                                Button {
                                    editingDocument = document
                                } label: {
                                    Label("Изменить", systemImage: "pencil")
                                }
                                if let url = AttachmentsStore.absoluteURL(for: document.filePath) {
                                    ShareLink(item: url) {
                                        Label("Поделиться", systemImage: "square.and.arrow.up")
                                    }
                                }
                                Button(role: .destructive) {
                                    delete(document)
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                    }
                }
                .searchable(text: $searchText, prompt: "Поиск по имени и тегам")
                .overlay {
                    if documents.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    }
                }
            }
        }
        .navigationTitle(project == nil ? "Документы" : "Документы проекта")
        .navigationBarTitleDisplayMode(project == nil ? .large : .inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingFileImporter = true
                    } label: {
                        Label("Из файлов", systemImage: "folder")
                    }
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label("Из фототеки", systemImage: "photo")
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Добавить документ")
            }
            ToolbarItem(placement: .topBarLeading) {
                Picker("Тип", selection: $kindFilter) {
                    Text("Все").tag(DocumentKind?.none)
                    ForEach(DocumentKind.allCases) { kind in
                        Text(kind.title).tag(DocumentKind?.some(kind))
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.content, .data, .item],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
        .onChange(of: photoItem) { _, newItem in
            Task {
                await handlePhotoImport(newItem)
            }
        }
        .sheet(item: $editingDocument) { document in
            NavigationStack {
                DocumentFormView(document: document)
            }
        }
        .sheet(item: $previewURL) { url in
            NavigationStack {
                QuickLookPreview(url: url)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle(url.lastPathComponent)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                previewURL = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.body.weight(.semibold))
                            }
                            .accessibilityLabel("Закрыть")
                        }
                    }
            }
        }
        .alert("Ошибка импорта", isPresented: .constant(importError != nil)) {
            Button("OK") { importError = nil }
        } message: {
            Text(importError ?? "")
        }
    }

    // MARK: - Импорт

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            do {
                try importFile(from: url, fallbackTitle: url.deletingPathExtension().lastPathComponent)
            } catch {
                importError = error.localizedDescription
            }
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        case .failure(let error):
            importError = error.localizedDescription
        }
    }

    private func handlePhotoImport(_ item: PhotosPickerItem?) async {
        guard let item,
              let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        do {
            let tempURL = try writeTempJPEG(image)
            let path = try AttachmentsStore.copyDocument(from: tempURL)
            try? FileManager.default.removeItem(at: tempURL)
            createDocument(path: path, title: "Фото \(Date().formatted(date: .numeric, time: .shortened))")
            photoItem = nil
        } catch {
            importError = error.localizedDescription
        }
    }

    /// Фото из фототеки сначала пишется во временный JPEG, затем копируется во вложения.
    private func writeTempJPEG(_ image: UIImage) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")
        guard let data = image.jpegData(compressionQuality: 0.9) else {
            throw CocoaError(.coderInvalidValue)
        }
        try data.write(to: url)
        return url
    }

    private func importFile(from url: URL, fallbackTitle: String) throws {
        let path = try AttachmentsStore.copyDocument(from: url)
        createDocument(path: path, title: fallbackTitle)
    }

    private func createDocument(path: String, title: String) {
        let document = DocumentItem(
            title: title.isEmpty ? "Документ" : title,
            kind: .other,
            filePath: path,
            fileSize: AttachmentsStore.fileSize(for: path)
        )
        document.project = project
        context.insert(document)
        try? context.save()
        editingDocument = document
    }

    private func delete(_ document: DocumentItem) {
        AttachmentsStore.delete(relativePath: document.filePath)
        context.delete(document)
        try? context.save()
    }
}

/// Строка документа: имя, тип, размер, дата, теги.
private struct DocumentRow: View {
    let document: DocumentItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(document.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(document.kind.title)
                        .font(.caption2)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.blue.opacity(0.12), in: Capsule())
                        .foregroundStyle(.blue)
                    Text(document.addedAt.formatted(date: .numeric, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(ByteCountFormatter.string(fromByteCount: Int64(document.fileSize), countStyle: .file))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !document.tags.isEmpty {
                    Text(document.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.vertical, 2)
    }

    private var iconName: String {
        let ext = (document.filePath as NSString).pathExtension.lowercased()
        switch ext {
        case "pdf": return "doc.text.fill"
        case "jpg", "jpeg", "png", "heic": return "photo"
        case "doc", "docx": return "doc.plaintext"
        default: return "doc.fill"
        }
    }
}

/// Редактирование карточки документа: имя, тип, теги.
struct DocumentFormView: View {
    @Environment(\.dismiss) private var dismiss

    let document: DocumentItem

    @State private var title: String = ""
    @State private var kind: DocumentKind = .other
    @State private var tagsText: String = ""

    var body: some View {
        Form {
            Section("Документ") {
                TextField("Название", text: $title)
                Picker("Тип", selection: $kind) {
                    ForEach(DocumentKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                TextField("Теги (через запятую)", text: $tagsText)
            }
        }
        .navigationTitle("Документ")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Сохранить") { save() }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear {
            title = document.title
            kind = document.kind
            tagsText = document.tags.joined(separator: ", ")
        }
    }

    private func save() {
        document.title = title.trimmingCharacters(in: .whitespaces)
        document.kind = kind
        document.tags = tagsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        dismiss()
    }
}

/// Просмотр документа через QuickLook (PDF, изображения, офисные форматы).
struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as QLPreviewItem
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
