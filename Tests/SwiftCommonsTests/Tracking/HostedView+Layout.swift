import SwiftUI
import TestCommonsUI

extension HostedView {
    /// Hosts a view across the whole window. A window without a scene still reserves the
    /// device's safe area on iOS, which would shrink the small viewports these tests measure.
    static func edgeToEdge(_ content: Content, size: CGSize) -> HostedView {
        let hosted = HostedView(content, size: size)
        #if !os(macOS)
        hosted.hosting.safeAreaRegions = []
        hosted.layoutHierarchy()
        #endif
        return hosted
    }

    /// Applies pending root view changes to the platform hierarchy.
    func layoutHierarchy() {
        #if os(macOS)
        hosting.layoutSubtreeIfNeeded()
        #else
        hosting.view.setNeedsLayout()
        hosting.view.layoutIfNeeded()
        #endif
    }
}
