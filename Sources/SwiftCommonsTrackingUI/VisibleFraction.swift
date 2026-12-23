import CoreGraphics

/// The share of an element's area that is inside the screen and its scroll viewports.
enum VisibleFraction {
    /// Returns the visible share of `size`, from 0 to 1.
    ///
    /// The clips are intersected before the area is measured, so an element cut off on two axes
    /// counts only the overlapping part.
    /// - Parameters:
    ///   - size: The element's size.
    ///   - clips: The screen and viewport bounds, in the element's own coordinate space.
    static func value(size: CGSize, clips: [CGRect]) -> Double {
        guard size.width > 0, size.height > 0 else { return 0 }
        let visible = clips.reduce(CGRect(origin: .zero, size: size)) { $0.intersection($1) }
        guard !visible.isNull, !visible.isEmpty else { return 0 }
        return (visible.width * visible.height) / (size.width * size.height)
    }

    /// Whether `fraction` satisfies `threshold`. A fully hidden element never does, even when
    /// the threshold is zero.
    static func meets(_ threshold: Double, fraction: Double) -> Bool {
        fraction > 0 && fraction >= threshold
    }
}
