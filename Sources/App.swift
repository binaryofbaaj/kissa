import Foundation

// ---------------------------------------------------------------- terminal

private var quitFlag: sig_atomic_t = 0

private final class Terminal {
    private var saved = termios()
    private var active = false
    func open() {
        guard tcgetattr(STDIN_FILENO, &saved) == 0 else { return }
        var mode = saved
        mode.c_lflag &= ~tcflag_t(ICANON | ECHO)
        tcsetattr(STDIN_FILENO, TCSANOW, &mode)
        active = true
        write("\u{1b}[?1049h\u{1b}[?25l\u{1b}[?7l\u{1b}[2J")
    }
    func close() {
        guard active else { return }
        write("\u{1b}[0m\u{1b}[?7h\u{1b}[?25h\u{1b}[?1049l")
        tcsetattr(STDIN_FILENO, TCSANOW, &saved)
        active = false
    }
    func keys() -> [UInt8] {
        var item = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
        guard poll(&item, 1, 0) > 0 else { return [] }
        var bytes = [UInt8](repeating: 0, count: 32)
        let n = read(STDIN_FILENO, &bytes, bytes.count)
        guard n > 0 else { return [113] }
        let chunk = Array(bytes.prefix(n))
        if chunk == [27] { return [113] }
        return chunk.contains(27) ? [] : chunk
    }
}

private func write(_ s: String) { FileHandle.standardOutput.write(Data(s.utf8)) }

private func terminalSize() -> (Int, Int) {
    var size = winsize()
    _ = ioctl(STDOUT_FILENO, TIOCGWINSZ, &size)
    return (size.ws_col > 0 ? min(240, Int(size.ws_col)) : 100, size.ws_row > 0 ? min(80, Int(size.ws_row)) : 30)
}

// ---------------------------------------------------------------- state

private final class Conditions {
    private let lock = NSLock()
    private var report: Report?
    var value: Report? { lock.lock(); defer { lock.unlock() }; return report }
    func set(_ r: Report?) { lock.lock(); report = r; lock.unlock() }
}

private func clock(_ date: Date) -> String {
    let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date)
}

private func caption(place: Place?, report: Report?, sky: Sky, date: Date, override: Bool) -> String {
    var parts = ["喫茶 kissa"]
    if let place { parts.append(place.name.components(separatedBy: ",").first ?? place.name) }
    if let temp = report?.temperature, !override { parts.append(String(format: "%.0f°", temp)) }
    parts.append(sky.words + (override || place == nil ? " (pretend)" : ""))
    parts.append(clock(date))
    return parts.joined(separator: "  ·  ")
}

// ---------------------------------------------------------------- main

@main struct Kissa {
    static let usage = """
    kissa: a lo-fi café window in your terminal, with the weather outside.

      kissa                   Sit by the window (w changes the weather, r plays a soft rain sound, q leaves)
      kissa --city "Kyoto"    Use your city's real weather (saved; from Open-Meteo, free, no account)
      kissa --weather snow    Pretend: clear, cloudy, fog, drizzle, rain, snow or storm
      kissa --time 21:30      Pretend it's another time of day
      kissa --once            Print the scene once and exit
      kissa --forget          Forget the saved city
    """

    static func main() {
        var args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--help") || args.contains("-h") { print(usage); return }
        if args == ["--forget"] { try? FileManager.default.removeItem(at: Weather.placeFile); print("City forgotten."); return }
        if let i = args.firstIndex(of: "--city") {
            guard i + 1 < args.count else { fail("Use --city NAME") }
            print("Looking up \(args[i + 1])...")
            guard let place = Weather.find(city: args[i + 1]) else { fail("Couldn't find \(args[i + 1]). Check the spelling or your connection.") }
            do { try Weather.save(place) } catch { fail("Couldn't save the city.") }
            print("Saved \(place.name). The window now shows its weather.")
            args.removeSubrange(i...i + 1)
            if args.isEmpty { return }
        }
        var forced: Sky?, hourOverride: Double?
        if let i = args.firstIndex(of: "--weather") {
            guard i + 1 < args.count, let s = Sky(rawValue: args[i + 1].lowercased()) else {
                fail("Use --weather " + Sky.allCases.map(\.rawValue).joined(separator: "|"))
            }
            forced = s; args.removeSubrange(i...i + 1)
        }
        if let i = args.firstIndex(of: "--time") {
            let parts = i + 1 < args.count ? args[i + 1].split(separator: ":").compactMap { Double($0) } : []
            guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { fail("Use --time HH:MM") }
            hourOverride = parts[0] + parts[1] / 60; args.removeSubrange(i...i + 1)
        }
        let once = args == ["--once"]
        guard once || args.isEmpty else { fail(usage) }

        let place = Weather.savedPlace()
        let conditions = Conditions()
        let color = ProcessInfo.processInfo.environment["NO_COLOR"] == nil
        let tty = isatty(STDOUT_FILENO) == 1
        let cafe = Cafe()
        func hourNow() -> Double {
            if let hourOverride { return hourOverride }
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            return Double(c.hour ?? 21) + Double(c.minute ?? 0) / 60
        }
        func displayTime() -> Date {
            guard let h = hourOverride else { return Date() }
            return Calendar.current.date(bySettingHour: Int(h), minute: Int((h - floor(h)) * 60), second: 0, of: Date()) ?? Date()
        }

        if once || !tty || isatty(STDIN_FILENO) != 1 {
            if forced == nil, let place { conditions.set(Weather.current(at: place)) }
            let sky = forced ?? conditions.value?.sky ?? .rain
            let env = ProcessInfo.processInfo.environment
            var (w, h) = tty ? terminalSize() : (100, 30)
            if let c = env["COLUMNS"].flatMap(Int.init), let l = env["LINES"].flatMap(Int.init) { (w, h) = (c, l) }
            var text = ""
            for step in 0...30 {
                var canvas = Canvas(w, h - 1)
                cafe.draw(into: &canvas, sky: sky, hour: hourNow(), time: 4 + Double(step) * 0.2,
                          caption: caption(place: place, report: conditions.value, sky: sky, date: displayTime(), override: forced != nil),
                          hints: false)
                text = canvas.render(color: color && (tty || env["FORCE_COLOR"] != nil))
            }
            print(text)
            return
        }

        // Live: check the weather every 15 minutes in the background.
        if let place, forced == nil {
            Thread {
                while quitFlag == 0 {
                    if let r = Weather.current(at: place) { conditions.set(r) }
                    for _ in 0..<900 where quitFlag == 0 { sleep(1) }
                }
            }.start()
        }
        signal(SIGINT) { _ in quitFlag = 1 }
        signal(SIGTERM) { _ in quitFlag = 1 }
        signal(SIGHUP) { _ in quitFlag = 1 }
        let terminal = Terminal()
        terminal.open()
        defer { terminal.close() }
        let sound = RainSound()
        let start = ProcessInfo.processInfo.systemUptime
        var size = (0, 0), chosen = forced
        while quitFlag == 0 {
            for key in terminal.keys() {
                switch key {
                case 113, 81, 3: quitFlag = 1
                case 119, 87: // w: try each kind of weather, then back to the real one
                    let all = Sky.allCases
                    if let s = chosen, let i = all.firstIndex(of: s) { chosen = i + 1 < all.count ? all[i + 1] : forced }
                    else { chosen = all[0] }
                case 114, 82: sound.toggle()
                default: break
                }
            }
            let sky = chosen ?? conditions.value?.sky ?? (place == nil ? .rain : .cloudy)
            sound.set(intensity: sky == .storm ? 1 : sky == .rain ? 0.8 : sky == .drizzle ? 0.45 : 0.25)
            let now = ProcessInfo.processInfo.systemUptime
            let s = terminalSize()
            let clear = s != size ? "\u{1b}[2J" : ""
            size = s
            var canvas = Canvas(s.0, s.1)
            var line = caption(place: place, report: conditions.value, sky: sky, date: displayTime(), override: chosen != nil)
            if sound.playing { line += "  ·  ♪" }
            cafe.draw(into: &canvas, sky: sky, hour: hourNow(), time: now - start, caption: line, hints: true)
            write(clear + "\u{1b}[H" + canvas.render(color: color))
            usleep(80_000)
        }
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("kissa: \(message)\n".utf8))
        exit(1)
    }
}
