import Foundation

/// Один JSON-файл на телефоне и копия его предыдущей версии.
struct Storage {
    let file: URL

    private var backup: URL { file.appendingPathExtension("backup") }

    static var live: Storage {
        Storage(file: URL.applicationSupportDirectory.appending(path: "my-day.json"))
    }

    /// Возвращает `nil`, если сохранённых данных ещё нет.
    func load() -> AppData? {
        if let data = read(file) { return data }

        // Нечитаемый файл не затираем, а откладываем рядом: данные можно будет достать.
        if FileManager.default.fileExists(atPath: file.path) {
            let name = "my-day-damaged-\(Int(Date().timeIntervalSince1970)).json"
            try? FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent().appending(path: name))
        }
        return read(backup)
    }

    func save(_ data: AppData) throws {
        let content = try JSONEncoder().encode(data)
        let files = FileManager.default
        try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if files.fileExists(atPath: file.path) {
            try? files.removeItem(at: backup)
            try? files.copyItem(at: file, to: backup)
        }
        try content.write(to: file, options: .atomic)
    }

    private func read(_ url: URL) -> AppData? {
        guard let content = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AppData.self, from: content)
    }
}
