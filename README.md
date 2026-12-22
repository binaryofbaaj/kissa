# kissa 喫茶

**A lo-fi café window in your terminal, with your real weather outside.**

Pull up a seat by the window. The sky follows your clock through dawn, day, dusk and night, and outside it's doing whatever the weather is doing where you live: rain streaking past the street lamps, snow drifting, fog over the street, the odd flash of a thunderstorm. Raindrops slide down the glass, people hurry past under umbrellas, the city's windows light up one by one, a cat dozes on the sill and the coffee keeps steaming. Press `r` for a soft rain sound.

![a rainy night at kissa](docs/preview.png)

![snow at dusk, a clear noon, fog at dawn, a midnight storm](docs/weathers.png)

## Install

**macOS 13 or later**, Apple Silicon or Intel, in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/kissa/main/install.sh | sh
```

Then tell it where you are, once:

```sh
kissa --city "Kyoto"
kissa
```

**Windows 10 or 11**, in PowerShell or Windows Terminal:

```powershell
irm https://raw.githubusercontent.com/binaryofbaaj/kissa/main/install.ps1 | iex
```

On Windows the café is quiet: the rain sound (`r`) is macOS only.

**From source:** `git clone https://github.com/binaryofbaaj/kissa && cd kissa && make install` (on Windows, with [Swift](https://www.swift.org/install/windows/) installed: `.\build.ps1`)

**Uninstall:** `rm ~/.local/bin/kissa && rm -rf ~/.config/kissa` (on Windows: `Remove-Item -Recurse $env:LOCALAPPDATA\Programs\kissa`)

## Use

```sh
kissa                     # sit by the window
kissa --city "Lisbon"     # use a city's real weather (saved)
kissa --weather snow      # pretend: clear, cloudy, fog, drizzle, rain, snow, storm
kissa --time 21:30        # pretend it's another time of day
kissa --once              # print the scene once and exit
kissa --forget            # forget the saved city
```

| Key | Action |
| --- | --- |
| `w` | Try each kind of weather, then back to the real one |
| `r` | A soft rain sound on or off (made live from filtered noise, no audio files) |
| `q`, `Esc` | Leave |

Without a city, it's always a rainy evening, which is a fine default for a café.

## Weather and privacy

The weather comes from [Open-Meteo](https://open-meteo.com), which is free and needs no account or key. `kissa --city` looks the city up once with Open-Meteo's geocoder and saves its name and coordinates in `~/.config/kissa/place.json`. After that, kissa asks for the current conditions every 15 minutes, sending only the coordinates rounded to about 1 km. Nothing else leaves your Mac.

## How it's painted

Unlike most terminal art, kissa paints with background colours as well as characters, so each cell is a pixel of colour with a character on top. `Sources/Cafe.swift` builds the scene in layers:

1. the sky gradient for the time of day, and drifting clouds with soft `░` edges;
2. a hazy far skyline and nearer buildings whose windows switch on and off;
3. street lamps with a warm glow and wet reflections;
4. passers-by, rain, snow or fog;
5. drops on the glass that stick and slide;
6. the steel window frame, a neon sign, the cat, the plant, the lamp, and the oak table with a mug of coffee.

## Build

```sh
make            # .build/kissa
make install    # ~/.local/bin/kissa
make dist       # universal release package: dist/kissa-macos.tar.gz
.\build.ps1 -Package   # Windows release package: dist\kissa-windows-x64.zip
```
