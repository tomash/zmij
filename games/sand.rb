# Sand: a falling-sand box. Left mouse pours, right mouse erases; 1 sand,
# 2 water, 3 stone; C clears. Sand piles and sinks through water, water
# spreads. Every grain is plain Ruby -- compare the frame rate on CRuby with
# the Spinel build. `ruby games/sand.rb 1200 bench` (or `./build/sand 1200
# bench`) runs 1200 frames uncapped and prints where the time went.
require_relative '../lib/zmij'

W = 800
H = 450
CELL = 4
GW = W / CELL
GH = H / CELL

EMPTY = 0
SAND = 1
WATER = 2
STONE = 3
NAMES = ['erase', 'sand', 'water', 'stone']

# a few shades of each, picked per grain when it is poured
def shades(r, g, b)
  [0.85, 0.92, 1.0].map { |k| Color.from_u8((r * k).to_i, (g * k).to_i, (b * k).to_i, 255) }
end
COLORS = [[], shades(230, 190, 110), shades(60, 120, 220), shades(120, 115, 125)]

class Box
  def initialize
    @kind = Array.new(GW * GH, EMPTY)
    @shade = Array.new(GW * GH, 0)
    @moved = Array.new(GW * GH, 0)
    @tick = 0
    @seed = 1
  end

  # a coin flip, kept in Ruby: one raylib call per grain would cost more
  # than the grain's own step
  def coin
    @seed = (@seed * 1103515245 + 12345) & 0x7fffffff
    (@seed >> 16) & 1
  end

  def clear
    (GW * GH).times do |i|
      @kind[i] = EMPTY
    end
  end

  def put(x, y, kind)
    return if x < 0 || y < 0 || x >= GW || y >= GH
    i = y * GW + x
    return if kind != EMPTY && @kind[i] != EMPTY && kind != STONE
    @kind[i] = kind
    @shade[i] = GetRandomValue(0, 2)
  end

  def brush(cx, cy, r, kind, density)
    (-r..r).each do |dy|
      (-r..r).each do |dx|
        next if dx * dx + dy * dy > r * r
        put(cx + dx, cy + dy, kind) if kind == EMPTY || kind == STONE || GetRandomValue(0, 99) < density
      end
    end
  end

  def free?(x, y) = x >= 0 && x < GW && y < GH && @kind[y * GW + x] == EMPTY

  # what a falling grain may move into: empty space, or water for sand
  def yields?(x, y, kind)
    return false if x < 0 || x >= GW || y >= GH
    k = @kind[y * GW + x]
    k == EMPTY || (kind == SAND && k == WATER)
  end

  def swap(i, j)
    k = @kind[i]
    @kind[i] = @kind[j]
    @kind[j] = k
    s = @shade[i]
    @shade[i] = @shade[j]
    @shade[j] = s
    @moved[j] = @tick
    @moved[i] = @tick if @kind[i] != EMPTY
  end

  # one step, bottom row first so a grain falls only once per step; the row
  # is walked left to right and right to left in turn so piles stay even
  def step
    @tick += 1
    flip = @tick.odd?
    y = GH - 2
    while y >= 0
      GW.times do |n|
        x = flip ? GW - 1 - n : n
        i = y * GW + x
        kind = @kind[i]
        next if kind == EMPTY || kind == STONE || @moved[i] == @tick
        side = coin == 0 ? -1 : 1
        if yields?(x, y + 1, kind)
          swap(i, i + GW)
        elsif yields?(x + side, y + 1, kind)
          swap(i, i + GW + side)
        elsif yields?(x - side, y + 1, kind)
          swap(i, i + GW - side)
        elsif kind == WATER
          # water runs sideways, a few cells at a time, until it levels out
          d = flow(x, y, side)
          d = flow(x, y, -side) if d == 0
          swap(i, i + d) if d != 0
        end
      end
      y -= 1
    end
  end

  def flow(x, y, dir)
    d = 0
    d += 1 while d < 8 && free?(x + dir * (d + 1), y)
    d * dir
  end

  # each row as runs of one color: one rectangle per run, not per grain
  def draw
    GH.times do |y|
      x = 0
      row = y * GW
      while x < GW
        kind = @kind[row + x]
        if kind == EMPTY
          x += 1
          next
        end
        shade = @shade[row + x]
        run = 1
        run += 1 while x + run < GW && @kind[row + x + run] == kind && @shade[row + x + run] == shade
        DrawRectangle(x * CELL, y * CELL, run * CELL, CELL, COLORS[kind][shade])
        x += run
      end
    end
  end

  def count
    n = 0
    @kind.each { |k| n += 1 if k == SAND || k == WATER }
    n
  end
end

# a few ledges to pour onto
def ledges(box)
  [[20, 40, 60], [110, 60, 70], [60, 85, 90], [150, 95, 40]].each do |x, y, len|
    len.times do |i|
      box.put(x + i, y + i / 6, STONE)
      box.put(x + i, y + i / 6 + 1, STONE)
    end
  end
end

bench = ARGV.size > 1 && ARGV[1] == 'bench'

InitWindow(W, H, "zmij: sand")
SetTargetFPS(bench ? 0 : 60)
SetRandomSeed(9)

box = Box.new
ledges(box)
if bench
  # a heavy, repeatable load: the top two thirds poured full at once
  (GH * 2 / 3).times do |y|
    GW.times { |x| box.put(x, y, x < GW / 2 ? SAND : WATER) if GetRandomValue(0, 99) < 70 }
  end
end
tool = SAND
frame = 0
demo = Zmij.frame_limit > 0
step_time = 0.0
draw_time = 0.0
started = GetTime()

until WindowShouldClose()
  frame += 1
  tool = SAND if IsKeyPressed(KEY_ONE)
  tool = WATER if IsKeyPressed(KEY_TWO)
  tool = STONE if IsKeyPressed(KEY_THREE)
  if IsKeyPressed(KEY_C)
    box.clear
    ledges(box)
  end

  mouse = GetMousePosition()
  mx = (mouse.x / CELL).to_i
  my = (mouse.y / CELL).to_i
  if IsMouseButtonDown(MOUSE_BUTTON_LEFT)
    box.brush(mx, my, 3, tool, 25)
  elsif IsMouseButtonDown(MOUSE_BUTTON_RIGHT)
    box.brush(mx, my, 5, EMPTY, 100)
  end
  if demo
    # screenshot runs pour from two spouts
    box.brush(45, 4, 2, SAND, 40)
    box.brush(140, 4, 2, WATER, 25) if frame > 30
  end

  t0 = GetTime()
  box.step
  t1 = GetTime()

  BeginDrawing()
  ClearBackground(Color.from_u8(16, 16, 24, 255))
  box.draw
  DrawCircleLines(mx * CELL, my * CELL, (tool == EMPTY ? 5 : 3) * CELL * 1.0, Fade(RAYWHITE, 0.5))
  DrawRectangle(8, 6, 470, 52, Fade(BLACK, 0.5))
  DrawText("#{NAMES[tool]}  (1 sand, 2 water, 3 stone, C clear)", 16, 10, 20, RAYWHITE)
  DrawText("#{GetFPS()} fps  #{box.count} grains", 16, 34, 20, GRAY)
  EndDrawing()
  step_time += t1 - t0
  draw_time += GetTime() - t1

  break if Zmij.done?(frame, "sand")
end

if bench
  total = GetTime() - started
  per = 1000.0 / frame
  puts "#{frame} frames, #{box.count} grains at the end: #{(frame / total * 10.0).round / 10.0} fps"
  puts "per frame: step #{(step_time * per * 100.0).round / 100.0} ms, draw #{(draw_time * per * 100.0).round / 100.0} ms, total #{(total * per * 100.0).round / 100.0} ms"
end

CloseWindow()
