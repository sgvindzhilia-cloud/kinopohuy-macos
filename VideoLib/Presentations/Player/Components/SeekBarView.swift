import AVKit
import ComposableArchitecture
import SwiftUI

struct SeekBarView: View {
    @Environment(StoreOf<PlayerFeature>.self) private var store

    var body: some View {
        SliderWithTextView(value: Binding {
            store.currentTime
        } set: { time in
            store.send(.seek(time))
        }, inRange: 0 ... store.duration, buffers: store.loadedTimeRanges, activeFillColor: KP.fg, fillColor: KP.fg.opacity(0.92), emptyColor: .white.opacity(0.28), height: 6, thumbnails: store.thumbnails) { _ in }
            .frame(height: 25)
    }
}
