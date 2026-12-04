import BelayCore
import BelaySupport
import Foundation
import Testing

@testable import BelayProviders

/// The two ways a generic target can be narrower than "anything under this
/// folder": a path filter, and a processor-time reading instead of files.
@Suite("GenericProvider filters and load")
struct GenericLoadAndFilterTests {
    private let scratch = GenericScratch()

    private func collector(on provider: GenericProvider) async -> SignalCollector {
        let collector = SignalCollector()
        await collector.attach(to: await provider.signals)
        return collector
    }

    @Test("A path filter counts only changes inside a folder of that name")
    func pathFilterNarrowsTheWatch() async throws {
        let root = scratch.folder("cursor-projects")
        let chat = root.appendingPathComponent("site/agent-transcripts/abc", isDirectory: true)
        let noise = root.appendingPathComponent("site/terminals", isDirectory: true)
        for folder in [chat, noise] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let target = GenericTarget(
            displayName: "Cursor", watchedFolder: root, pathFilter: "agent-transcripts", latency: 0.1)
        let provider = GenericProvider(targets: [target])
        let collector = await self.collector(on: provider)

        try await provider.start()
        try? await Task.sleep(nanoseconds: 400_000_000)
        // FSEvents may still deliver the creation of the folders above after
        // the stream starts, and a folder made inside the filter is a change
        // inside it. Count from wherever that leaves us.
        let before = await collector.settle().count
        scratch.write("shell state", to: "1.txt", in: noise)
        #expect(await collector.settle().count == before)

        scratch.write("{}", to: "abc.jsonl", in: chat)
        let after = await collector.wait(for: before + 1, timeout: 6)
        #expect(after.count == before + 1)
        #expect(after.last?.activity == .working)

        await provider.stop()
        await collector.stop()
    }

    @Test("A file that merely carries the filter's name is not inside it")
    func pathFilterIgnoresFileNames() async {
        let root = URL(fileURLWithPath: "/tmp/belay-filter-root")
        let target = GenericTarget(
            displayName: "Cursor", watchedFolder: root, pathFilter: "agent-transcripts")
        let provider = GenericProvider(targets: [target])
        let collector = await self.collector(on: provider)
        try? await provider.start()
        await provider.handle(changedPaths: [root.path + "/site/agent-transcripts"])
        #expect(await collector.settle().isEmpty)
        await provider.stop()
        await collector.stop()
    }

    @Test("A busy process is work, a resting one is not, and quiet ends it")
    func loadAboveThresholdIsWork() async throws {
        let cpu = LoadBox(0)
        let clock = SteppedClock()
        let target = GenericTarget(displayName: "Ollama", processName: "ollama", busyAbove: 0.1)
        let provider = GenericProvider(
            targets: [target], clock: clock, roster: RosterBox(["ollama"]).scan, load: cpu.read)
        let collector = await self.collector(on: provider)
        try await provider.start()

        // First reading only sets the baseline; a resting server adds nothing.
        await provider.sweepForLoad(now: clock.now)
        clock.advance(5)
        cpu.set(0.1)
        await provider.sweepForLoad(now: clock.now)
        #expect(await collector.settle().isEmpty)

        // 4 s of CPU in 5 s of wall time.
        clock.advance(5)
        cpu.set(4.1)
        await provider.sweepForLoad(now: clock.now)
        #expect(await collector.wait(for: 1, timeout: 6).first?.activity == .working)

        clock.advance(60)
        await provider.sweepForLoad(now: clock.now)
        await provider.sweepForIdle(now: clock.now)
        #expect(await collector.wait(for: 2, timeout: 6).last?.activity == .idle)

        await provider.stop()
        await collector.stop()
    }

    @Test("A restarted process starts its count over without reading as work")
    func loadResetIsNotWork() async throws {
        let cpu = LoadBox(500)
        let clock = SteppedClock()
        let target = GenericTarget(displayName: "Ollama", processName: "ollama", busyAbove: 0.1)
        let provider = GenericProvider(
            targets: [target], clock: clock, roster: RosterBox(["ollama"]).scan, load: cpu.read)
        let collector = await self.collector(on: provider)
        try await provider.start()

        await provider.sweepForLoad(now: clock.now)
        clock.advance(5)
        cpu.set(0.2)
        await provider.sweepForLoad(now: clock.now)
        cpu.set(nil)
        clock.advance(5)
        await provider.sweepForLoad(now: clock.now)
        #expect(await collector.settle().isEmpty)

        await provider.stop()
        await collector.stop()
    }

    @Test("This process's own CPU time reads, and grows with work")
    func cpuSecondsReadsARealProcess() {
        let before = ProcessLoad.cpuSeconds(pid: getpid())
        var sink = 0.0
        for index in 0..<3_000_000 { sink += Double(index).squareRoot() }
        let after = ProcessLoad.cpuSeconds(pid: getpid())
        #expect(sink > 0)
        #expect(before != nil)
        #expect((after ?? 0) > (before ?? .infinity))
    }
}

/// A CPU reading a test can move by hand.
final class LoadBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Double?
    init(_ value: Double?) { self.value = value }
    func set(_ value: Double?) { lock.withLock { self.value = value } }
    var read: @Sendable (String) -> Double? {
        { [self] _ in lock.withLock { value } }
    }
}
