import Foundation

enum Light { case dawn, day, dusk, night
    init(hour h: Double) {
        if h < 5.5 || h >= 20 { self = .night } else if h < 7.5 { self = .dawn } else if h < 17.5 { self = .day } else { self = .dusk }
    }
    var dark: Bool { self == .night }
}

// Sky gradients, top to bottom.
private func skyColors(_ light: Light, _ sky: Sky) -> [UInt8] {
    switch (light, sky.grey) {
    case (.night, false): return [16, 17, 17, 17, 18, 18, 18, 24]
    case (.night, true): return [232, 233, 233, 234, 234, 235, 235, 236]
    case (.dawn, false): return [60, 61, 97, 133, 168, 174, 216, 223]
    case (.dawn, true): return [239, 240, 241, 242, 243, 244, 245, 246]
    case (.day, false): return [25, 25, 31, 32, 38, 74, 110, 153]
    case (.day, true): return [243, 244, 245, 246, 247, 248, 249, 250]
    case (.dusk, false): return [54, 54, 55, 91, 133, 168, 209, 215]
    case (.dusk, true): return [236, 237, 238, 239, 240, 241, 242, 243]
    }
}

struct Walker { var x: Double, dir: Double, speed: Double, umbrella: UInt8?, coat: UInt8, born: Double }
struct Drop { var x: Double, y: Double, speed: Double, pauseUntil: Double }

final class Cafe {
    var walkers: [Walker] = []
    var drops: [Drop] = []
    var nextWalker = 1.5, flashAt = -10.0, nextFlash = 8.0
    var lastTime = 0.0

    func draw(into c: inout Canvas, sky: Sky, hour: Double, time t: Double, caption: String, hints: Bool) {
        let dt = max(0, min(0.5, t - lastTime)); lastTime = t
        let light = Light(hour: hour)
        let W = c.w, H = c.h
        let wall: UInt8 = 234, wood: UInt8 = 236, woodDark: UInt8 = 95

        // ------------------------------------------------ room and window frame
        c.fill(0, 0, W, H, wall)
        for y in 0..<H { for x in stride(from: 3, to: W, by: 6) where hash(x, y, 1) < 0.7 { c.put(x, y, "┊", 235) } } // wallpaper
        let wx0 = max(4, W / 12), wx1 = W - max(4, W / 12)
        let tableTop = H - max(3, H / 7)
        let wy0 = 2, wy1 = max(wy0 + 6, tableTop - 2)
        let innerW = wx1 - wx0, innerH = wy1 - wy0
        let my = wy0 + innerH * 2 / 5, mx = (wx0 + wx1) / 2

        // ------------------------------------------------ outside
        let colors = skyColors(light, sky)
        let flash = sky == .storm && t - flashAt < 0.14
        if sky == .storm && t > nextFlash { flashAt = t; nextFlash = t + Double.random(in: 5...16) }
        let street = innerH - 2                       // sidewalk rows start here (glass-relative)
        let sidewalk: UInt8 = light.dark ? (sky.wet ? 235 : 236) : (sky.wet ? 243 : 246)
        for y in 0..<innerH { for x in 0..<innerW {
            let gx = wx0 + x, gy = wy0 + y
            let v = Double(y) / Double(innerH)
            var b = colors[min(colors.count - 1, Int(v * Double(colors.count)))]
            if flash { b = v < 0.6 ? 255 : 252 }
            // Clouds drifting across.
            let cl = fbm(Double(x) * 0.045 + t * 0.012, Double(y) * 0.22, 3)
            let cover = sky == .clear ? 0.72 : sky == .cloudy ? 0.5 : 0.56
            if !flash && cl > cover && v < 0.7 {
                b = light.dark ? (sky.grey ? 237 : 236) : light == .day ? (sky.grey ? 250 : 255) : (sky.grey ? 244 : 181)
            }
            c.paint(gx, gy, b)
            c.put(gx, gy, " ", 0)
            // A soft edge where cloud meets sky.
            if !flash && cl > cover - 0.035 && cl <= cover && v < 0.7 {
                c.put(gx, gy, "░", light.dark ? 237 : light == .day ? (sky.grey ? 251 : 254) : 244)
            }
            // Stars on clear nights.
            if light == .night && !sky.grey && v < 0.55 && hash(x, y, 2) < 0.025 {
                c.put(gx, gy, hash(x, y, Int(t * 0.7)) < 0.85 ? "·" : "+", hash(x, y, 4) < 0.3 ? 250 : 244)
            }
            if y >= street { c.paint(gx, gy, sidewalk) }
        }}

        // Sun or moon.
        if !sky.grey {
            let arc = light == .night ? ((hour + 4).truncatingRemainder(dividingBy: 24) / 10) : (hour - 6) / 13
            let sx = wx0 + Int(Double(innerW) * (0.15 + 0.7 * max(0, min(1, arc))))
            let sy = wy0 + 1 + Int(Double(innerH) * 0.35 * (1 - sin(max(0, min(1, arc)) * .pi)))
            if light == .night { c.put(sx, sy, "●", 230); c.put(sx + 1, sy, " ", 230) }
            else if light == .day {
                for dy in -1...1 { for dx in -3...3 where abs(dx) + abs(dy) * 2 <= 3 { c.paint(sx + dx, sy + dy, abs(dx) <= 1 && dy == 0 ? 231 : 229) } }
            } else { for dx in -2...2 { c.paint(sx + dx, sy, 216) } }
        }

        // City: a hazy far skyline, then nearer buildings with lit windows.
        let far: UInt8 = light.dark ? 235 : light == .day ? (sky.grey ? 245 : 110) : (sky.grey ? 240 : 97)
        let near: UInt8 = light.dark ? 233 : light == .day ? (sky.grey ? 242 : 67) : (sky.grey ? 238 : 60)
        for x in 0..<innerW {
            let gx = wx0 + x
            let fh = Int(Double(innerH) * (0.32 + 0.3 * noise(Double(x / 9) * 0.9, 0.5, 7)))
            let nh = Int(Double(innerH) * (0.18 + 0.28 * noise(Double((x + 3) / 6) * 1.3, 0.5, 9)))
            if sky != .fog {
                for y in (street - fh)..<street where y >= 0 { c.paint(gx, wy0 + y, far) }
            }
            for y in (street - nh)..<street where y >= 0 {
                c.paint(gx, wy0 + y, sky == .fog ? (light.dark ? 236 : 248) : near)
                c.put(gx, wy0 + y, " ", 0)
                // Windows: some lit, the odd one switching on or off.
                if x % 3 == 1 && (street - y) % 2 == 0 && y > street - nh + 1 {
                    let on = hash(x, y, 31 + Int(t / 23 + hash(x, y, 5) * 9)) < (light.dark ? 0.5 : 0.25)
                    c.put(gx, wy0 + y, "▪", on ? (light.dark ? (hash(x, y, 6) < 0.6 ? 222 : 229) : 187) : (light.dark ? 235 : 145))
                }
            }
        }

        // Street lamps, glowing at night, with reflections when the ground is wet.
        for lx in stride(from: 7, to: innerW - 3, by: 26) {
            let gx = wx0 + lx
            for y in (street - 5)..<street { c.put(gx, wy0 + y, "│", light.dark ? 241 : 239) }
            c.put(gx, wy0 + street - 6, light.dark || light == .dusk ? "◉" : "○", light.dark || light == .dusk ? 229 : 250)
            if light.dark || light == .dusk {
                for dx in -2...2 where dx != 0 { c.paint(gx + dx, wy0 + street - 6, 58) }
                c.paint(gx, wy0 + street - 7, 58); c.paint(gx, wy0 + street - 5, 58)
                if sky.wet { for dx in -1...1 { c.put(gx + dx, wy0 + street + 1, "▒", 136) } }
            }
        }

        // People walking by, under umbrellas when it rains.
        if t > nextWalker {
            let right = Bool.random()
            let brollies: [UInt8] = [131, 67, 179, 96, 30, 168, 238]
            walkers.append(Walker(x: right ? -4 : Double(innerW + 3), dir: right ? 1 : -1, speed: Double.random(in: 2.5...5),
                                  umbrella: sky.wet || (sky == .snow && Bool.random()) ? brollies.randomElement()! : nil,
                                  coat: light.dark ? [244, 246, 249, 181].randomElement()! : [236, 238, 59, 95].randomElement()!, born: t))
            nextWalker = t + Double.random(in: 3...11)
        }
        for i in walkers.indices { walkers[i].x += walkers[i].dir * walkers[i].speed * dt }
        walkers.removeAll { $0.x < -6 || $0.x > Double(innerW + 6) }
        for p in walkers {
            let px = wx0 + Int(p.x), feet = wy0 + street + 1
            let step = Int((t - p.born) * p.speed * 1.2) % 2 == 0
            func put(_ dx: Int, _ dy: Int, _ g: Unicode.Scalar, _ col: UInt8) {
                let x = px + dx, y = feet + dy
                if x >= wx0 && x < wx1 && y >= wy0 && y < wy1 { c.put(x, y, g, col) }
            }
            if let u = p.umbrella { put(-1, -3, "╭", u); put(0, -3, "─", u); put(1, -3, "╮", u); put(0, -2, "o", p.coat); put(0, -1, "│", p.coat) }
            else { put(0, -2, "o", p.coat); put(-1, -1, "/", p.coat); put(0, -1, "│", p.coat); put(1, -1, "\\", p.coat) }
            if step { put(-1, 0, "/", p.coat); put(1, 0, "\\", p.coat) } else { put(0, 0, "│", p.coat) }
        }

        // Rain, drizzle or snow outside.
        let count: Int = sky == .rain ? innerW * innerH / 9 : sky == .storm ? innerW * innerH / 6 : sky == .drizzle ? innerW * innerH / 30
            : sky == .snow ? innerW * innerH / 22 : 0
        let fallColor: UInt8 = light.dark ? 67 : 110
        for i in 0..<count {
            let speed = sky == .snow ? 2.5 + hash(i, 1, 2) * 2 : 18 + hash(i, 1, 2) * 10
            let yy = (hash(i, 2, 3) * Double(innerH) + t * speed).truncatingRemainder(dividingBy: Double(innerH))
            var xx = hash(i, 3, 4) * Double(innerW)
            if sky == .snow { xx += sin(t * 0.8 + Double(i)) * 1.5 }
            else { xx -= yy * 0.25 }
            let gx = wx0 + Int(xx.truncatingRemainder(dividingBy: Double(innerW)) + (xx < 0 ? Double(innerW) : 0)), gy = wy0 + Int(yy)
            if sky == .snow { c.put(gx, gy, hash(i, 5, 6) < 0.5 ? "*" : "·", 255) }
            else { c.put(gx, gy, sky == .drizzle ? "." : "╱", fallColor) }
        }

        // Fog lies low over the street.
        if sky == .fog {
            for y in 0..<innerH where Double(y) > Double(innerH) * 0.35 { for x in 0..<innerW {
                if fbm(Double(x) * 0.05 + t * 0.03, Double(y) * 0.3, 8) > 0.42 { c.paint(wx0 + x, wy0 + y, light.dark ? 238 : 251) }
            }}
        }

        // Raindrops sliding down the glass.
        if sky.wet {
            let want = sky == .drizzle ? innerW / 6 : innerW / 3
            while drops.count < want {
                drops.append(Drop(x: Double.random(in: 0..<Double(innerW)), y: Double.random(in: -3..<Double(innerH) * 0.6),
                                  speed: Double.random(in: 0.6...3), pauseUntil: 0))
            }
        } else { drops.removeAll() }
        for i in drops.indices {
            if t > drops[i].pauseUntil { drops[i].y += drops[i].speed * dt }
            if hash(i, Int(t * 2), 9) < 0.02 { drops[i].pauseUntil = t + Double.random(in: 0.3...2) } // sticks, then slides
        }
        drops.removeAll { $0.y > Double(innerH) }
        for d in drops {
            let gx = wx0 + Int(d.x)
            for k in 0..<3 {
                let gy = wy0 + Int(d.y) - k
                guard gy >= wy0 && gy < wy1 else { continue }
                c.put(gx, gy, k == 0 ? "o" : k == 1 ? ":" : ".", k == 0 ? (light.dark ? 152 : 195) : (light.dark ? 66 : 152))
            }
        }

        // ------------------------------------------------ the window frame and mullions
        for x in (wx0 - 2)..<(wx1 + 2) { c.paint(x, wy0 - 1, wood); c.put(x, wy0 - 1, " ", 0); c.paint(x, wy1, wood); c.put(x, wy1, " ", 0) }
        for y in (wy0 - 1)...wy1 { for x in [wx0 - 2, wx0 - 1, wx1, wx1 + 1, mx - 1, mx] { c.paint(x, y, wood); c.put(x, y, " ", 0) } }
        for x in wx0..<wx1 { c.paint(x, my, wood); c.put(x, my, " ", 0) }
        for x in (wx0 - 3)..<(wx1 + 3) { c.paint(x, wy1 + 1, 137); c.put(x, wy1 + 1, "▔", 180) } // the sill

        // A neon sign hung in the window.
        let signX = wx1 - 13, signY = wy0 + 1
        if signX > mx + 2 {
            let flicker = hash(Int(t * 6), 0, 7) < 0.03
            let pink: UInt8 = light == .day && !sky.grey ? 168 : 211
            c.text(signX, signY, "喫茶", flicker ? 238 : pink)
            c.text(signX + 5, signY, "kissa", pink)
            c.text(signX, signY + 1, "~~~~~~~~~~", light.dark ? 89 : 132)
        }

        // A cat asleep on the sill, and a little plant.
        let catX = wx0 + 2, catY = wy1 - 3
        let tail: String = Int(t / 3) % 5 == 0 ? ")" : "~"
        c.sprite(catX, catY, [" /\\_/\\", "( -.- )", " (___)" + tail], 180)
        let plantX = wx1 - 9
        c.sprite(plantX, wy1 - 3, ["  ,|,", " \\\\|//", "  [_]"], 71)
        c.sprite(plantX, wy1 - 1, ["  [_]"], 137)

        // A lamp hanging in the café.
        let lampX = wx0 + innerW / 4
        for y in 0..<(wy0 + 1) { c.put(lampX + 2, y, "│", 238) }
        c.text(lampX, wy0 + 1, "╱▔▔▔╲", 136)
        c.text(lampX + 1, wy0 + 2, "◡", 229)

        // ------------------------------------------------ the table and the coffee
        for y in tableTop..<H { for x in 0..<W {
            c.paint(x, y, y == tableTop ? 137 : 95)
            c.put(x, y, y == tableTop ? "▔" : (hash(x / 4, y, 3) < 0.4 ? "─" : " "), y == tableTop ? 180 : 131)
        }}
        let cupX = Int(Double(W) * 0.6), cupY = tableTop - 3
        for k in 0..<3 { // steam
            let sx = cupX + 3 + Int((sin(t * 1.3 + Double(k) * 1.7) * 1.4).rounded())
            let sy = cupY - 1 - k
            let s: Unicode.Scalar = (Int(t * 2) + k) % 2 == 0 ? "(" : ")"
            if sy >= 0 { c.put(sx, sy, s, k == 2 ? 240 : 245) }
        }
        for x in cupX..<(cupX + 7) {                        // a white mug of coffee
            c.paint(x, cupY, 52); c.put(x, cupY, "~", 94)
            c.paint(x, cupY + 1, 254); c.put(x, cupY + 1, " ", 0)
            c.paint(x, cupY + 2, 252); c.put(x, cupY + 2, " ", 0)
        }
        c.put(cupX + 7, cupY + 1, "◗", 254); c.put(cupX + 2, cupY + 2, "♥", 174)
        for x in (cupX - 2)..<(cupX + 10) { c.put(x, tableTop, "▔", 255) }  // the saucer

        // ------------------------------------------------ caption on the table
        let w = Canvas.width(caption)
        c.text(max(1, (W - w) / 2), H - 1, caption, 223)
        if hints { c.text(1, 0, "w weather  ·  r rain sound  ·  q quit", 238) }
    }
}
