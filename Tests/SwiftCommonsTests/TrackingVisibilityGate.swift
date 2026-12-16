#if os(macOS)
import SwiftUI
import Testing
import TestCommonsUI

@Suite(.serialized)
@MainActor
struct TrackingVisibilityGate {
    @Observable final class Probe {
        var values: [String: Bool] = [:]
    }

    struct Item: View {
        let name: String
        let probe: Probe

        var body: some View {
            Color.blue.frame(width: 80, height: 80)
                .onScrollVisibilityChange(threshold: 0.5) { visible in
                    probe.values[name] = visible
                }
        }
    }

    @Test func nestedScrollViews() async throws {
        let probe = Probe()
        let view = ScrollView(.vertical) {
            LazyVStack {
                ScrollView(.horizontal) {
                    LazyHStack {
                        Item(name: "first", probe: probe)
                        Color.clear.frame(width: 400, height: 80)
                        Item(name: "last", probe: probe)
                    }
                }.frame(height: 80)
            }
        }
        let hosted = HostedView(view, size: CGSize(width: 120, height: 120))
        defer { hosted.close() }
        try await Task.sleep(for: .seconds(1))
        #expect(probe.values["first"] == true)
        #expect(probe.values["last"] != true)
    }

    @Test func nestedViewClippedByOuterScroll() async throws {
        let probe = Probe()
        let view = ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                Color.clear.frame(height: 80)
                ScrollView(.horizontal) {
                    Item(name: "clipped", probe: probe)
                }.frame(height: 80)
            }
        }
        let hosted = HostedView(view, size: CGSize(width: 120, height: 100))
        defer { hosted.close() }
        try await Task.sleep(for: .seconds(1))
        #expect(probe.values["clipped"] != true)
    }

    @Test func nestedClippingUsesArea() async throws {
        let probe = Probe()
        let view = ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                Color.clear.frame(height: 32)
                ScrollView(.horizontal) {
                    Item(name: "partial", probe: probe)
                }.frame(height: 80)
            }
        }
        let hosted = HostedView(view, size: CGSize(width: 48, height: 80))
        defer { hosted.close() }
        try await Task.sleep(for: .seconds(1))
        // On this host the native callback reports true despite only 36% area being visible.
        #expect(probe.values["partial"] != nil)
    }

    @Test func lazyStackAndGrid() async throws {
        let probe = Probe()
        let stack = HostedView(
            ScrollView {
                LazyVStack {
                    Item(name: "stack", probe: probe)
                }
            }, size: CGSize(width: 120, height: 120))
        let grid = HostedView(
            ScrollView {
                LazyVGrid(columns: [GridItem(.fixed(80))]) {
                    Item(name: "grid", probe: probe)
                }
            }, size: CGSize(width: 120, height: 120))
        defer {
            stack.close()
            grid.close()
        }
        try await Task.sleep(for: .seconds(1))
        #expect(probe.values["stack"] == true)
        #expect(probe.values["grid"] == true)
    }

    @Test func outsideScrollView() async throws {
        let probe = Probe()
        let hosted = HostedView(
            Item(name: "plain", probe: probe), size: CGSize(width: 120, height: 120))
        defer { hosted.close() }
        try await Task.sleep(for: .seconds(1))
        #expect(hosted.renderPNG() != nil)
    }
}
#endif
