# Cavern: SPACE (or a click) flaps; fly the little dragon through the gaps
# between the rocks. The sounds are made here, sample by sample, and the best
# score is kept in a file between runs.
require_relative '../lib/zmij'

W = 800
H = 450
GROUND = H - 30.0
BEST_FILE = '.cavern-best'

# A sound as a .wav file's bytes: 16-bit mono samples, each one the block's
# value at that moment (t in seconds, from 0 to 1 over the sound's length).
RATE = 22050

def wav_bytes(seconds)
  n = (RATE * seconds).to_i
  samples = []
  n.times do |i|
    v = yield(i.to_f / RATE, i.to_f / n)
    samples << (v.clamp(-1.0, 1.0) * 12000.0).to_i
  end
  data = samples.pack('s<*')
  ['RIFF', 36 + data.bytesize, 'WAVE', 'fmt ', 16, 1, 1, RATE, RATE * 2, 2, 16,
   'data', data.bytesize].pack('a4Va4a4VvvVVvva4V') + data
end

# The statically linked bindings (the web build) have no Sound yet: raylib's
# Sound holds a struct inside it, which they cannot declare. There the game
# stays silent.
if defined?(ZMIJ_STATIC) && ZMIJ_STATIC
  def make_sound(bytes) = nil
  def play(sound) = nil
  def unload(sound) = nil
else
  def make_sound(bytes)
    wave = LoadWaveFromMemory('.wav', bytes, bytes.bytesize)
    sound = LoadSoundFromWave(wave)
    UnloadWave(wave)
    sound
  end

  def play(sound) = PlaySound(sound)
  def unload(sound) = UnloadSound(sound)
end

def square(t, freq) = Math.sin(t * freq * 2.0 * Math::PI) >= 0.0 ? 1.0 : -1.0

def load_best = File.exist?(BEST_FILE) ? File.read(BEST_FILE).to_i : 0

class Dragon
  X = 200.0
  RADIUS = 13.0
  GRAVITY = 1100.0
  FLAP = -340.0

  attr_reader :y

  TAIL = 9

  def initialize
    @y = H / 2.0
    @vy = 0.0
    @trail = []
  end

  def flap
    @vy = FLAP
  end

  def update(dt)
    @vy += GRAVITY * dt
    @y += @vy * dt
    @y = RADIUS if @y < RADIUS
    remember
  end

  # past heights, newest first: the tail follows where the head has been
  def remember
    @trail.unshift(@y)
    @trail.pop while @trail.size > TAIL * 3
  end

  def down? = @y + RADIUS >= GROUND

  def falling? = @vy > 0.0

  def bob(t)
    @y = H / 2.0 + Math.sin(t * 4.0) * 8.0
    remember
  end

  def draw
    DrawCircleGradient(Vector2.create(X, @y), 90.0, Fade(ORANGE, 0.18), Fade(ORANGE, 0.0))
    tail = Color.from_u8(60, 160, 110, 255)
    TAIL.downto(1) do |i|
      ty = @trail[[i * 3, @trail.size - 1].min] || @y
      DrawCircleV(Vector2.create(X - i * 8.0, ty), RADIUS * (1.0 - i * 0.075), tail)
    end
    head = Color.from_u8(90, 200, 130, 255)
    DrawCircleV(Vector2.create(X, @y), RADIUS, head)
    # wing: up while rising, down while falling
    wy = @vy < 0.0 ? -14.0 : 10.0
    DrawTriangle(Vector2.create(X - 12.0, @y), Vector2.create(X + 2.0, @y),
                 Vector2.create(X - 8.0, @y + wy), Color.from_u8(40, 120, 90, 255))
    DrawTriangle(Vector2.create(X + 2.0, @y - RADIUS + 2.0), Vector2.create(X - 4.0, @y - RADIUS + 3.0),
                 Vector2.create(X - 3.0, @y - RADIUS - 6.0), GOLD)
    eye = Vector2.create(X + 5.0, @y - 3.0)
    DrawCircleV(eye, 3.2, GOLD)
    DrawCircleV(eye, 1.4, BLACK)
    if @vy < -200.0
      DrawCircleV(Vector2.create(X + RADIUS + 5.0, @y + 2.0), 3.0, ORANGE)
      DrawCircleV(Vector2.create(X + RADIUS + 10.0, @y + 1.0), 2.0, YELLOW)
    end
  end
end

class Gate
  WIDTH = 64.0
  GAP = 130.0

  attr_reader :x, :gap_y
  attr_accessor :passed

  def initialize(x)
    @x = x
    @gap_y = GetRandomValue(70, (GROUND - 70.0 - GAP).to_i).to_f
    @passed = false
  end

  def update(dt, speed)
    @x -= speed * dt
  end

  def gone? = @x < -WIDTH

  def hits?(dragon)
    r = Dragon::RADIUS - 2.0
    return false if Dragon::X + r < @x || Dragon::X - r > @x + WIDTH
    dragon.y - r < @gap_y || dragon.y + r > @gap_y + GAP
  end

  # a stalactite down to the gap and a stalagmite up from it
  def draw
    rock = Color.from_u8(78, 68, 92, 255)
    edge = Color.from_u8(110, 98, 128, 255)
    tip = 22.0
    DrawRectangleRec(Rectangle.create(@x, 0.0, WIDTH, @gap_y - tip), rock)
    DrawTriangle(Vector2.create(@x, @gap_y - tip), Vector2.create(@x + WIDTH / 2.0, @gap_y),
                 Vector2.create(@x + WIDTH, @gap_y - tip), rock)
    bottom = @gap_y + Gate::GAP
    DrawRectangleRec(Rectangle.create(@x, bottom + tip, WIDTH, GROUND - bottom - tip), rock)
    DrawTriangle(Vector2.create(@x, bottom + tip), Vector2.create(@x + WIDTH, bottom + tip),
                 Vector2.create(@x + WIDTH / 2.0, bottom), rock)
    DrawRectangleRec(Rectangle.create(@x + 6.0, 0.0, 6.0, @gap_y - tip - 8.0), edge)
    DrawRectangleRec(Rectangle.create(@x + 6.0, bottom + tip + 8.0, 6.0, GROUND - bottom - tip - 8.0), edge)
  end
end

SPACING = 260.0

def make_gates
  gates = []
  3.times { |i| gates << Gate.new(W + 100.0 + i * SPACING) }
  gates
end

InitWindow(W, H, "zmij: cavern")
InitAudioDevice()
SetTargetFPS(60)
SetRandomSeed(5)

# a rising chirp, a two-note chime, and a short burst of noise
flap_sound = make_sound(wav_bytes(0.09) { |t, p| square(t, 220.0 + 500.0 * p) * (1.0 - p) * 0.5 })
point_sound = make_sound(wav_bytes(0.22) { |t, p| Math.sin(t * (p < 0.4 ? 988.0 : 1319.0) * 2.0 * Math::PI) * (1.0 - p) })
crash_sound = make_sound(wav_bytes(0.35) { |_t, p| (GetRandomValue(-1000, 1000) / 1000.0) * (1.0 - p) * 0.7 })

dragon = Dragon.new
gates = make_gates
state = :ready
score = 0
best = load_best
t = 0.0
ground_x = 0.0
frame = 0
demo = Zmij.frame_limit > 0

until WindowShouldClose()
  dt = GetFrameTime()
  t += dt
  frame += 1
  tap = IsKeyPressed(KEY_SPACE) || IsKeyPressed(KEY_UP) || IsMouseButtonPressed(MOUSE_BUTTON_LEFT)
  speed = 150.0 + score * 4.0

  if state == :ready
    dragon.bob(t)
    ground_x -= speed * dt
    if tap || demo
      state = :flying
      dragon.flap
      play(flap_sound)
    end
  elsif state == :flying
    # screenshot runs fly themselves: flap when below the next gap's middle
    if demo
      nxt = gates.find { |g| g.x + Gate::WIDTH > Dragon::X - Dragon::RADIUS }
      aim = nxt ? nxt.gap_y + Gate::GAP * 0.7 : H / 2.0
      tap = dragon.y > aim && dragon.falling?
    end
    if tap
      dragon.flap
      play(flap_sound)
    end
    dragon.update(dt)
    ground_x -= speed * dt
    gates.each { |g| g.update(dt, speed) }
    if gates.first.gone?
      gates.shift
      gates << Gate.new(gates.last.x + SPACING)
    end
    gates.each do |g|
      next if g.passed || g.x + Gate::WIDTH > Dragon::X
      g.passed = true
      score += 1
      play(point_sound)
    end
    if dragon.down? || gates.any? { |g| g.hits?(dragon) }
      state = :over
      play(crash_sound)
      if score > best
        best = score
        File.write(BEST_FILE, best.to_s)
      end
    end
  elsif state == :over
    dragon.update(dt) unless dragon.down?
    if IsKeyPressed(KEY_ENTER)
      dragon = Dragon.new
      gates = make_gates
      score = 0
      state = :ready
    end
  end
  ground_x += 40.0 while ground_x < -40.0

  BeginDrawing()
  ClearBackground(Color.from_u8(22, 18, 32, 255))
  gates.each(&:draw)
  DrawRectangleRec(Rectangle.create(0.0, GROUND, W.to_f, H - GROUND), Color.from_u8(48, 40, 58, 255))
  pebble = Color.from_u8(70, 60, 84, 255)
  22.times { |i| DrawCircleV(Vector2.create(ground_x + i * 40.0, GROUND + 8.0), 5.0, pebble) }
  dragon.draw
  DrawText(score.to_s, W / 2 - MeasureText(score.to_s, 48) / 2, 30, 48, RAYWHITE)
  DrawText("best #{best}", W - 110, 10, 20, RAYWHITE)
  DrawText("SPACE to flap", W / 2 - 75, H / 2 + 60, 20, RAYWHITE) if state == :ready
  DrawText("Game over - ENTER to retry", 250, H / 2 - 12, 24, RED) if state == :over
  EndDrawing()

  break if Zmij.done?(frame, "cavern")
end

unload(flap_sound)
unload(point_sound)
unload(crash_sound)
CloseAudioDevice()
CloseWindow()
