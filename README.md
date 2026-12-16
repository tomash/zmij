# zmij

Small games in Ruby with [raylib](https://www.raylib.com/). Each one runs as an
ordinary script on **CRuby**, or compiles with
**[Spinel](https://github.com/matz/spinel)** into a single native binary, from
the same source.

*Żmij* is a many-headed dragon of Slavic folklore: one body, more than one head.

| coins | breakout | snake | rocks |
|---|---|---|---|
| ![coins](shots/coins.png) | ![breakout](shots/breakout.png) | ![snake](shots/snake.png) | ![rocks](shots/rocks.png) |
| **cavern** | **maze** | **sand** | |
| ![cavern](shots/cavern.png) | ![maze](shots/maze.png) | ![sand](shots/sand.png) | |

## How it works

The games use [raylib-bindings](https://github.com/vaiorabbit/raylib-bindings),
an existing raylib binding for Ruby built on the `ffi` gem. CRuby runs it with
the `ffi` gem. Spinel compiles it as it stands, through its own implementation
of the `ffi` gem's API, including structs passed by value (`Color`, `Vector2`,
`Rectangle`).

[`lib/zmij.rb`](lib/zmij.rb) is the only glue. It loads the bindings against
the system raylib, includes `Raylib` so calls read as in C
(`DrawText(...)`), and adds a frame limit used for screenshots.

```ruby
require_relative '../lib/zmij'

InitWindow(800, 450, "hello")
until WindowShouldClose()
  BeginDrawing()
  ClearBackground(RAYWHITE)
  DrawCircleV(Vector2.create(400, 225), 50, RED)
  EndDrawing()
end
CloseWindow()
```

## Setup

```sh
git clone https://github.com/tomash/zmij
cd zmij
```

You need **raylib** (6.x) installed as a shared library: for example
`pacman -S raylib` on Arch/Manjaro, `brew install raylib` on macOS, or a source
build. The games look for `/usr/lib/libraylib.so`; set `RAYLIB_LIB` to point
elsewhere.

The bindings' Ruby sources are vendored in
[`vendor/raylib-bindings`](vendor/raylib-bindings) (zlib license, kept with
them), taken from upstream `main`. `tools/update-bindings.sh` refreshes them.
The prebuilt libraries that repository ships are not included; the system
raylib is used.

### CRuby

```sh
gem install ffi
make run GAME=snake          # or: ruby games/snake.rb
```

### Spinel

Build [Spinel](https://github.com/matz/spinel) from a recent master (tested at
`86c056b18`), then:

```sh
make play GAME=snake SPINEL=/path/to/spinel/spinel
make all                     # every game into build/
```

The first compile of a game takes a few minutes: it compiles all ~6000 lines of
the bindings. The result is a single native binary of about 3 MB that links
only against raylib and libc.

### In a browser

The same games build for the web with
[Spinel](https://github.com/matz/spinel)'s `--target=wasm32-emscripten` and
[Emscripten](https://emscripten.org/):

```sh
# once: raylib for the web, and spinel's runtime for emscripten
make -C ~/src/raylib/src PLATFORM=PLATFORM_WEB      # -> libraylib.web.a
make -C /path/to/spinel emscripten-rt

make web GAME=breakout SPINEL=/path/to/spinel/spinel \
  RAYLIB_WEB=~/src/raylib/src/libraylib.web.a
make serve                     # http://localhost:8000/breakout.html
```

A browser has no `dlopen`, so raylib cannot be looked up at run time as the
`ffi` gem does. The web build uses [`lib/raylib_static.rb`](lib/raylib_static.rb)
instead: the same `Raylib` API, generated from raylib-bindings by
[`tools/gen_static_bindings.rb`](tools/gen_static_bindings.rb) as Spinel's
statically linked `ffi_func` / `ffi_struct` declarations. `lib/zmij.rb` picks it
when Spinel is given `-D ZMIJ_STATIC`, so the game source does not change.
`make static GAME=x` uses it for a native build too: it compiles in seconds
rather than minutes, into a 600 KB binary. A struct inside a struct
(`Camera3D`'s `Vector3`s, `RenderTexture`'s `Texture`s) is declared flattened,
which keeps the C layout when all its fields are 4 bytes wide; reading such a
field gives a copy, so write `cam.position = v`, not `cam.position.x = 1`. A
few parts of raylib are not in it yet (structs with arrays, or with a nested
struct holding pointers, such as `Sound` and `Music`, and the functions that
take them); the generated file lists them at the end. That is why `cavern` is
silent in the browser.

## Games

| game | keys |
|---|---|
| [coins](games/coins.rb) | arrows move; collect all the coins before time runs out |
| [breakout](games/breakout.rb) | left/right move the paddle, SPACE launches |
| [snake](games/snake.rb) | arrows steer |
| [rocks](games/rocks.rb) | left/right turn, up thrusts, SPACE fires; big rocks split in two |
| [cavern](games/cavern.rb) | SPACE or a click flaps; keeps your best score in `.cavern-best` |
| [maze](games/maze.rb) | up/down (or W/S) walk, left/right (or A/D) turn; find the gold light |
| [sand](games/sand.rb) | left mouse pours, right erases; 1 sand, 2 water, 3 stone, C clears |

ENTER restarts after a round. Passing a frame count (`ruby games/snake.rb 90`
or `./build/snake 90`) runs that many frames, saves `shots/<game>.png` and
exits. `make shots` does that for every game on both runtimes.

### How much faster

`sand` steps every grain in plain Ruby, so it shows the difference best.
`ruby games/sand.rb 1200 bench` (or `./build/sand 1200 bench`) starts with
the box two thirds full, runs 1200 frames uncapped and prints the time per
frame. On a Ryzen 7 8845HS (Radeon 780M) (`vblank_mode=0`, so the frame
rate is not tied to the display), with about 15,500 grains:

| | fps | step | draw |
|---|---|---|---|
| CRuby 4.0 | 64 | 9.5 ms | 6.0 ms |
| CRuby 4.0 `--yjit` | 158 | 3.3 ms | 3.0 ms |
| Spinel | 174 | 0.20 ms | 5.5 ms |
| Spinel, static bindings | 810 | 0.16 ms | 1.1 ms |

The simulation step is about 50 times faster compiled than on plain CRuby,
and 20 times faster than with YJIT (which Ruby 4.0 ships but leaves off). Drawing is a few
thousand `DrawRectangle` calls a frame, so it mostly measures the cost of
calling raylib: Spinel's run-time `ffi` layer costs about as much per call as
CRuby's `ffi` gem without YJIT, while the static bindings call raylib directly.

## Writing a game that works on both

Spinel compiles Ruby ahead of time, inferring types instead of carrying them
at run time. Code that keeps each variable to one kind of value compiles
best. The games here stick to a few habits:

- one class per kind of thing (`Player`, `Coin`, `Brick`), with arrays of one class;
- numbers that stay floats (`0.0`, not `0`) where they are positions or speeds;
- raylib structs created once (`Rectangle.create`) and updated through their
  accessors (`rect.x = ...`), not re-created every frame.

## Tested with

- ruby 4.0.9, ffi 1.17.4
- Spinel `86c056b18` (native), `wasm32-emscripten` branch (web)
- Emscripten 7.0.0-git, Chromium
- raylib 6.2 on Linux x86_64

## License

MIT, see [LICENSE](LICENSE). raylib-bindings is under the zlib license; raylib
itself is zlib/libpng.
