import Defaults
import Dependencies
import Foundation
import Observation
import UIKit

extension Defaults.Keys {
    /// Downloads wait for Wi-Fi (Settings → «Загрузки»).
    static let downloadsOnWiFi = Key<Bool>("downloads_on_wifi", default: false)
}

/// Films and episodes kept on the iPhone, as the Mac app's downloads: the same choice of voice-over and quality. The
/// system carries them on while the app is away; two at a time, the rest in line.
@Observable
@MainActor
final class PhoneDownloads: NSObject {
    static let shared = PhoneDownloads()

    enum Phase: String, Codable {
        case queued, downloading, done, failed
    }

    struct Item: Identifiable, Codable, Equatable {
        let id: String
        let data: DownloadData
        var phase: Phase = .queued
        /// 0…1.
        var progress = 0.0
        var bytes: Int64 = 0
        /// Why it stopped.
        var problem: String?
        /// Where watching it was left, in seconds.
        var position = 0.0

        var name: String { data.details.nameRussian }
        var simple: MovieSimple { MovieSimple(movieId: data.details.movieId, name: name, poster: data.details.poster) }
        /// «1 сезон, 4 серия · Дубляж · 1080p».
        var place: String {
            var parts: [String] = []
            if let season = data.season, let episode = data.episode {
                parts.append("\(FilmScreen.seasonName(season)), \(FilmScreen.episodeName(episode))")
            }
            if !data.acting.name.isEmpty { parts.append(data.acting.name) }
            parts.append(data.quality)
            return parts.joined(separator: " · ")
        }
    }

    private(set) var items: [Item] = []

    /// The system woke the app for finished downloads: called once they are all put away.
    @ObservationIgnored var backgroundDone: (() -> Void)?
    @ObservationIgnored private var session: URLSession!
    @ObservationIgnored private var starting: Set<String> = []
    @ObservationIgnored @Dependency(\.getMovieVideoUseCase) private var getMovieVideoUseCase

    static let sessionId = "com.setria.phone.downloads"
    private static let atOnce = 2

    private static let folder: URL = {
        var url = URL.applicationSupportDirectory.appending(path: "Downloads", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        // Films don't belong in the iCloud backup.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }()

    private static let list = folder.appending(path: "downloads.json", directoryHint: .notDirectory)

    override private init() {
        super.init()
        items = (try? JSONDecoder().decode([Item].self, from: Data(contentsOf: Self.list))) ?? []

        let configuration = URLSessionConfiguration.background(withIdentifier: Self.sessionId)
        configuration.sessionSendsLaunchEvents = true
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)

        session.getAllTasks { @Sendable tasks in
            let running = Set(tasks.compactMap(\.taskDescription))
            Task { @MainActor in self.settle(running) }
        }
    }

    /// Whatever stopped halfway (the app was closed by hand) goes back in line.
    private func settle(_ running: Set<String>) {
        for index in items.indices where items[index].phase == .downloading && !running.contains(items[index].id) {
            items[index].phase = .queued
            items[index].progress = 0
        }
        save()
        pump()
    }

    // MARK: - What the screens ask

    static func id(_ movieId: String, _ season: MovieSeason?, _ episode: MovieEpisode?) -> String {
        "\(movieId)|\(season?.seasonId ?? "")|\(episode?.episodeId ?? "")"
    }

    func item(_ id: String) -> Item? {
        items.first { $0.id == id }
    }

    func file(_ item: Item) -> URL {
        let name = item.id.map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
        return Self.folder.appending(path: "\(name).mp4", directoryHint: .notDirectory)
    }

    func add(_ data: DownloadData) {
        put(data)
        save()
        pump()
    }

    private func put(_ data: DownloadData) {
        let id = Self.id(data.details.movieId, data.season, data.episode)
        if let old = self.item(id) {
            guard old.phase == .failed else { return }
            items.removeAll { $0.id == id }
        }
        items.insert(Item(id: id, data: data), at: 0)
    }

    /// All of a season, from its first episode.
    func addSeason(_ data: DownloadData) {
        for episode in (data.season?.episodes ?? []).reversed() {
            put(data.newEpisede(episode))
        }
        save()
        pump()
    }

    func retry(_ id: String) {
        update(id) {
            $0.phase = .queued
            $0.problem = nil
            $0.progress = 0
        }
        save()
        pump()
    }

    /// Stops it, or takes the file off the iPhone.
    func remove(_ id: String) {
        guard let item = self.item(id) else { return }
        items.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: file(item))
        save()
        session.getAllTasks { @Sendable tasks in
            tasks.filter { $0.taskDescription == id }.forEach { $0.cancel() }
        }
        pump()
    }

    func keepPosition(_ id: String, _ seconds: Double) {
        update(id) { $0.position = seconds }
        save()
    }

    // MARK: - Downloading

    /// Starts what's next in line while there's room.
    private func pump() {
        let busy = items.filter { $0.phase == .downloading }.count + starting.count
        guard busy < Self.atOnce else { return }
        // The newest are on top: the line is served from the top too, so a season goes from its first episode.
        for item in items.filter({ $0.phase == .queued && !starting.contains($0.id) }).prefix(Self.atOnce - busy) {
            start(item)
        }
    }

    private func start(_ item: Item) {
        starting.insert(item.id)
        // The address is asked for only now: it's good for a while, not for days.
        let time = UIApplication.shared.beginBackgroundTask()
        Task {
            defer {
                starting.remove(item.id)
                UIApplication.shared.endBackgroundTask(time)
                pump()
            }
            do {
                let video = try await getMovieVideoUseCase(voiceActing: item.data.acting, season: item.data.season, episode: item.data.episode, favs: item.data.details.favs)
                guard self.item(item.id) != nil else { return }
                guard !video.needPremium else { return fail(item.id, L("Эта озвучка только с премиумом")) }
                guard let url = video.getClosestTo(quality: item.data.quality)?.first else { return fail(item.id, L("Сайт не дал файл")) }

                var request = URLRequest(url: url)
                request.setValue(Const.userAgent, forHTTPHeaderField: "User-Agent")
                request.allowsCellularAccess = !Defaults[.downloadsOnWiFi]
                let task = session.downloadTask(with: request)
                task.taskDescription = item.id
                task.resume()
                update(item.id) { $0.phase = .downloading }
                save()
            } catch {
                fail(item.id, error.kpMessage)
            }
        }
    }

    private func fail(_ id: String, _ problem: String) {
        update(id) {
            $0.phase = .failed
            $0.problem = problem
        }
        save()
    }

    private func update(_ id: String, _ change: (inout Item) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }

    private func save() {
        try? JSONEncoder().encode(items).write(to: Self.list, options: .atomic)
    }

    // MARK: - From the system

    private func wrote(_ id: String, _ written: Int64, _ total: Int64) {
        guard total > 0, let item = self.item(id) else { return }
        let progress = Double(written) / Double(total)
        // A step at a time: every packet would redraw the page.
        guard progress - item.progress >= 0.005 || progress < item.progress else { return }
        update(id) {
            $0.progress = progress
            $0.bytes = total
        }
    }

    private func finished(_ id: String, _ location: URL, _ status: Int) {
        guard let item = self.item(id) else { return }
        guard (200 ..< 300).contains(status) else { return fail(id, L("Сайт ответил ошибкой \(status). Попробуйте позже.")) }
        let file = self.file(item)
        try? FileManager.default.removeItem(at: file)
        do {
            try FileManager.default.moveItem(at: location, to: file)
            update(id) {
                $0.phase = .done
                $0.progress = 1
            }
            save()
        } catch {
            fail(id, L("Не удалось сохранить: проверьте, есть ли место на айфоне"))
        }
    }

    private func ended(_ id: String, _ error: (any Error)?) {
        if let error, (error as? URLError)?.code != .cancelled { fail(id, error.kpMessage) }
        pump()
    }
}

extension PhoneDownloads: URLSessionDownloadDelegate {
    // All on the main queue, as the session was told.
    nonisolated func urlSession(_: URLSession, downloadTask: URLSessionDownloadTask, didWriteData _: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let id = downloadTask.taskDescription else { return }
        MainActor.assumeIsolated { wrote(id, totalBytesWritten, totalBytesExpectedToWrite) }
    }

    nonisolated func urlSession(_: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = downloadTask.taskDescription else { return }
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 200
        // Moved before this returns: the system deletes the file right after.
        MainActor.assumeIsolated { finished(id, location, status) }
    }

    nonisolated func urlSession(_: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let id = task.taskDescription else { return }
        MainActor.assumeIsolated { ended(id, error) }
    }

    nonisolated func urlSessionDidFinishEvents(forBackgroundURLSession _: URLSession) {
        MainActor.assumeIsolated {
            backgroundDone?()
            backgroundDone = nil
        }
    }
}
