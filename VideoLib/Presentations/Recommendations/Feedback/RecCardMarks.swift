import Dependencies
import Observation
import RecommenderCore
import SwiftUI

// MARK: - Doing and undoing

/// What one action changed, so «Вернуть» puts back exactly that: the rating it replaced, or the mark it set.
struct TitleActionUndo: Sendable, Equatable {
    let titleId: String
    let action: TitleAction
    /// The rating before a level was set (nil: there was none).
    let previousRating: Double?

    func revert(_ recommender: RecommenderClient) async {
        if action.rating != nil {
            if let previousRating {
                await recommender.rate(titleId, previousRating, .app)
            } else {
                await recommender.clearRating(titleId)
            }
        } else if let feedback = action.feedback {
            await recommender.removeFeedback(titleId, feedback)
        }
    }
}

extension TitleAction {
    /// Records it for a title (a rating, or a service mark) and says how to undo it.
    func perform(_ titleId: String, _ recommender: RecommenderClient, source: ExplicitRating.Source = .app) async -> TitleActionUndo {
        if let rating {
            let previous = await recommender.rating(titleId)
            await recommender.rate(titleId, rating, source)
            return TitleActionUndo(titleId: titleId, action: self, previousRating: previous)
        }
        if let feedback {
            await recommender.feedback(titleId, feedback)
        }
        return TitleActionUndo(titleId: titleId, action: self, previousRating: nil)
    }
}

// MARK: - What the cards remember

/// The titles acted on from a card's menu in this session: the card dims and says what happened («Больше не покажем»)
/// with «Вернуть», wherever that title's card is drawn (Home, a list, search), until the app quits. The recommender
/// itself keeps the action for good; this is only the visible echo, so a press is felt without a dialog.
@MainActor
@Observable
final class RecCardMarks {
    static let shared = RecCardMarks()

    struct Mark: Equatable {
        let action: TitleAction
        /// After «Уже смотрел», the level given from the card's «Как вам?».
        var rated: TasteLevel?
    }

    private(set) var marks: [String: Mark] = [:]

    /// The latest «Вернуть» (with a serial, so the same title twice still counts as a change): a screen that sorts by
    /// these marks (e.g. «Досмотреть»'s segments) puts the title back.
    struct Undone: Equatable {
        let titleId: String
        let serial: Int
    }

    private(set) var lastUndone: Undone?

    /// What each title's actions changed, oldest first: «Вернуть» reverts them newest first.
    @ObservationIgnored private var undos: [String: [TitleActionUndo]] = [:]
    /// Each title's work in order (record, take back, undo), so a quick second press never lands before the first.
    @ObservationIgnored private var queues: [String: Task<Void, Never>] = [:]
    @ObservationIgnored @Dependency(\.recommender) private var recommender

    func mark(_ titleId: String?) -> Mark? {
        titleId.flatMap { marks[$0] }
    }

    /// Records `action` for the title and shows it on its cards.
    func apply(_ action: TitleAction, to titleId: String) {
        withAnimation(.smooth(duration: 0.3)) {
            marks[titleId] = Mark(action: action)
        }
        record(action, for: titleId)
    }

    /// «Как вам?» on a card marked «Уже смотрел»: the level goes in too, and the card says so.
    func rate(_ level: TasteLevel, _ titleId: String) {
        guard var mark = marks[titleId] else {
            apply(TitleAction(level), to: titleId)
            return
        }
        // A second press on the same level takes it back, as the title page's buttons do.
        let previous = mark.rated
        mark.rated = TasteLevel.toggled(current: previous, tapped: level)
        withAnimation(.smooth(duration: 0.25)) {
            marks[titleId] = mark
        }
        if let rated = mark.rated {
            record(TitleAction(rated), for: titleId)
        } else if previous != nil {
            enqueue(titleId) { marks, recommender in
                guard let last = marks.undos[titleId]?.popLast() else { return }
                await last.revert(recommender)
            }
        }
    }

    /// «Вернуть»: everything done to the title from cards in this session is undone, newest first.
    func undo(_ titleId: String) {
        withAnimation(.smooth(duration: 0.3)) {
            marks[titleId] = nil
        }
        lastUndone = Undone(titleId: titleId, serial: (lastUndone?.serial ?? 0) + 1)
        enqueue(titleId) { marks, recommender in
            let undos = marks.undos.removeValue(forKey: titleId) ?? []
            for undo in undos.reversed() {
                await undo.revert(recommender)
            }
        }
    }

    /// The title's mark is gone (taken back on its page): the card stops saying so; what was recorded stays.
    func clear(_ titleId: String) {
        withAnimation(.smooth(duration: 0.3)) {
            marks[titleId] = nil
        }
        enqueue(titleId) { marks, _ in
            marks.undos[titleId] = nil
        }
    }

    /// «Очистить данные рекомендаций»: no card says otherwise any more.
    func forgetAll() {
        withAnimation(.smooth(duration: 0.3)) {
            marks = [:]
        }
        undos = [:]
    }

    private func record(_ action: TitleAction, for titleId: String) {
        enqueue(titleId) { marks, recommender in
            let undo = await action.perform(titleId, recommender)
            marks.undos[titleId, default: []].append(undo)
        }
    }

    private func enqueue(_ titleId: String, _ work: @escaping @MainActor @Sendable (RecCardMarks, RecommenderClient) async -> Void) {
        let recommender = recommender
        let previous = queues[titleId]
        queues[titleId] = Task {
            await previous?.value
            await work(self, recommender)
        }
    }
}

extension Notification.Name {
    /// A title was rated or marked seen on its page (the object is its id): what asks «подойдёт?» steps aside.
    static let recRatingChanged = Notification.Name("recRatingChanged")
}
