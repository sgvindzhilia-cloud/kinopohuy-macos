import AVKit
import SwiftUI

/// «Загрузки»: what's kept on the iPhone and what's on its way.
struct DownloadsScreen: View {
    @Environment(\.push) private var push

    private var downloads: PhoneDownloads { .shared }

    var body: some View {
        List {
            ForEach(downloads.items) { item in
                Button { tap(item) } label: { DownloadRow(item: item) }
                    .buttonStyle(.plain)
                    .listRowBackground(KP.surface)
                    .swipeActions {
                        Button(L("Удалить"), role: .destructive) { downloads.remove(item.id) }
                    }
                    .contextMenu {
                        Button(L("О фильме"), image: .hi("info.circle")) { push(.details(item.simple)) }
                        Button(L("Удалить"), image: .hi("trash"), role: .destructive) { downloads.remove(item.id) }
                    }
            }
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if downloads.items.isEmpty {
                EmptyNote(text: L("Здесь будут скачанные фильмы и серии. Кнопка загрузки — на странице фильма."), icon: "arrow.down.circle")
            }
        }
        .kpPage()
        .navigationTitle(L("Загрузки"))
        .toolbarTitleDisplayMode(.inline)
    }

    private func tap(_ item: PhoneDownloads.Item) {
        switch item.phase {
        case .done: OfflinePlayer.play(item)
        case .failed: downloads.retry(item.id)
        case .queued, .downloading: push(.details(item.simple))
        }
    }
}

private struct DownloadRow: View {
    let item: PhoneDownloads.Item

    private var status: String {
        switch item.phase {
        case .queued: L("В очереди")
        case .downloading: "\(Int(item.progress * 100)) %"
        case .done: item.bytes > 0 ? item.bytes.formatted(.byteCount(style: .file)) : L("Скачано")
        case .failed: (item.problem ?? L("Не скачалось")) + " " + L("Нажмите, чтобы повторить.")
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            Color.clear
                .frame(width: 52, height: 78)
                .overlay { Picture(url: item.data.details.poster, size: CGSize(width: 52, height: 78)) }
                .clipShape(.rect(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: item.name)
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(2)
                Text(verbatim: item.place)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(verbatim: status)
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(.secondary)
                if item.phase == .downloading { ProgressLine(value: item.progress).padding(.top, 2) }
            }
            Spacer(minLength: 0)
            if item.phase == .done { Picto(name: "play.fill", size: 20) }
        }
        .foregroundStyle(.white)
        .contentShape(Rectangle())
    }
}

/// The round download button's face: an arrow, a ring filling up, or a tick.
struct DownloadFace: View {
    let item: PhoneDownloads.Item?

    var body: some View {
        ZStack {
            switch item?.phase {
            case .downloading, .queued:
                Circle().stroke(.white.opacity(0.25), lineWidth: 2.5).frame(width: 24, height: 24)
                Circle()
                    .trim(from: 0, to: max(0.03, item?.progress ?? 0))
                    .stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 24, height: 24)
                RoundedRectangle(cornerRadius: 1.5).fill(.white).frame(width: 7, height: 7)
            case .done:
                Picto(name: "checkmark", size: 24)
            case .failed:
                Picto(name: "exclamationmark.circle", size: 24)
            case nil:
                Picto(name: "arrow.down.circle", size: 24)
            }
        }
        .foregroundStyle(.white)
    }
}

/// A downloaded film in the system's player: plays without the internet, from where it was left.
final class OfflinePlayer: AVPlayerViewController {
    private var itemId = ""
    private var ticks: Any?

    static func play(_ item: PhoneDownloads.Item) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }

        let film = AVPlayer(url: PhoneDownloads.shared.file(item))
        let screen = OfflinePlayer()
        screen.itemId = item.id
        screen.player = film
        screen.modalPresentationStyle = .fullScreen
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        if item.position > 10 { film.seek(to: CMTime(seconds: item.position, preferredTimescale: 600)) }

        PhoneAppDelegate.turn(to: .landscape)
        top.present(screen, animated: true) { film.play() }
        screen.ticks = film.addPeriodicTimeObserver(forInterval: CMTime(seconds: 15, preferredTimescale: 1), queue: .main) { [weak screen] _ in
            MainActor.assumeIsolated { screen?.keepPosition() }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isBeingDismissed else { return }
        keepPosition()
        if let ticks { player?.removeTimeObserver(ticks) }
        ticks = nil
        player?.pause()
        PhoneAppDelegate.turn(to: .portrait)
    }

    /// The credits count as watched: next time from the start.
    private func keepPosition() {
        guard let player else { return }
        let now = player.currentTime().seconds
        let length = player.currentItem?.duration.seconds ?? 0
        guard now.isFinite else { return }
        PhoneDownloads.shared.keepPosition(itemId, length.isFinite && length > 0 && now > length - 90 ? 0 : now)
    }
}
