import SwiftUI

// Apart from KP.swift: Kingfisher, imported there, has an ImageResource of its own.
extension ImageResource {
    static func hi(_ name: String) -> ImageResource {
        ImageResource(name: "hi.\(name)", bundle: .main)
    }
}
