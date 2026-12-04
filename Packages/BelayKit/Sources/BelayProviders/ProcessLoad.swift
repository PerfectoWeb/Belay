import Darwin
import Foundation

/// How much processor time a named tool has used so far.
///
/// The one question the generic provider asks of a tool that leaves no file
/// trail: is it busy. Two readings a tick apart answer it, and a tick is 5 s,
/// so this is two syscalls per matching process at the cadence the provider
/// already wakes at. `PROC_PIDTASKINFO` is the call, and not
/// `proc_pid_rusage`: the App Sandbox answers the first for the user's other
/// processes and refuses the second (probed 2026-12-04), so this works in
/// both builds.
enum ProcessLoad {
    /// Seconds of CPU summed over every process of this user with that name,
    /// or `nil` when none is running or none can be read.
    static func cpuSeconds(named name: String) -> Double? {
        guard let table = ProcessRoster.table() else { return nil }
        let wanted = name.lowercased()
        let short = String(wanted.prefix(ProcessRoster.commandNameLimit))
        var total: Double = 0
        var readAny = false
        for row in table where row.name == wanted || row.name == short {
            guard let seconds = cpuSeconds(pid: row.pid) else { continue }
            total += seconds
            readAny = true
        }
        return readAny ? total : nil
    }

    static func cpuSeconds(pid: pid_t) -> Double? {
        var info = proc_taskinfo()
        let size = Int32(MemoryLayout<proc_taskinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, size) == size else { return nil }
        return Double(info.pti_total_user &+ info.pti_total_system) * secondsPerTick
    }

    /// The counters are Mach ticks, which are not nanoseconds on Apple silicon.
    private static let secondsPerTick: Double = {
        var base = mach_timebase_info_data_t()
        mach_timebase_info(&base)
        return Double(base.numer) / Double(base.denom) / 1_000_000_000
    }()
}
