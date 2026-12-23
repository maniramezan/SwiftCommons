import CoreGraphics
import Testing

@testable import SwiftCommonsTrackingUI

@Suite struct VisibleFractionTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let name: String
        var size = CGSize(width: 100, height: 100)
        let clips: [CGRect]
        let expected: Double
        var testDescription: String { name }
    }

    @Test(arguments: [
        Case(name: "no clips", clips: [], expected: 1),
        Case(
            name: "larger clip", clips: [CGRect(x: -50, y: -50, width: 300, height: 300)],
            expected: 1),
        Case(
            name: "half cut off at the bottom", clips: [CGRect(x: 0, y: 0, width: 100, height: 50)],
            expected: 0.5),
        Case(
            name: "scrolled past the top", clips: [CGRect(x: 0, y: 75, width: 100, height: 400)],
            expected: 0.25),
        Case(
            name: "two axes combine",
            clips: [
                CGRect(x: 0, y: 0, width: 60, height: 100),
                CGRect(x: 0, y: 0, width: 100, height: 60),
            ], expected: 0.36),
        Case(
            name: "same-axis clips overlap",
            clips: [
                CGRect(x: 0, y: 0, width: 100, height: 60),
                CGRect(x: 0, y: 40, width: 100, height: 60),
            ], expected: 0.2),
        Case(
            name: "disjoint clips",
            clips: [
                CGRect(x: 0, y: 0, width: 100, height: 20),
                CGRect(x: 0, y: 80, width: 100, height: 20),
            ], expected: 0),
        Case(
            name: "touching edge", clips: [CGRect(x: 0, y: 100, width: 100, height: 100)],
            expected: 0),
        Case(
            name: "outside", clips: [CGRect(x: 200, y: 0, width: 100, height: 100)], expected: 0),
        Case(name: "empty clip", clips: [.zero], expected: 0),
        Case(name: "zero width", size: CGSize(width: 0, height: 100), clips: [], expected: 0),
        Case(name: "zero height", size: CGSize(width: 100, height: 0), clips: [], expected: 0),
    ])
    func value(testCase: Case) {
        let fraction = VisibleFraction.value(size: testCase.size, clips: testCase.clips)
        #expect(abs(fraction - testCase.expected) < 1e-9)
    }

    @Test(arguments: [
        (threshold: 0.5, fraction: 0.5, expected: true),
        (threshold: 0.5, fraction: 0.49, expected: false),
        (threshold: 1, fraction: 1, expected: true),
        (threshold: 1, fraction: 0.99, expected: false),
        (threshold: 0, fraction: 0.01, expected: true),
        (threshold: 0, fraction: 0, expected: false),
    ])
    func meetsThreshold(threshold: Double, fraction: Double, expected: Bool) {
        #expect(VisibleFraction.meets(threshold, fraction: fraction) == expected)
    }
}
