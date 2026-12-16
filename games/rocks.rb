# Rocks: left/right turn the ship, up thrusts, SPACE fires. Big rocks split
# in two when hit; clear them all for the next, bigger wave.
require_relative '../lib/zmij'

W = 800
H = 450

def wrap(v, max)
  if v < 0.0
    v + max
  elsif v >= max
    v - max
  else
    v
  end
end

def rnd(lo, hi) = lo + (hi - lo) * GetRandomValue(0, 1000) / 1000.0

class Ship
  RADIUS = 12.0
  TURN = 4.5
  THRUST = 260.0
  DRAG = 0.6

  attr_reader :x, :y, :angle, :safe

  def initialize
    @x = W / 2.0
    @y = H / 2.0
    @vx = 0.0
    @vy = 0.0
    @angle = -Math::PI / 2.0
    @thrusting = false
    @safe = 0.0
  end

  # back to the middle, invulnerable for a couple of seconds
  def respawn
    @x = W / 2.0
    @y = H / 2.0
    @vx = 0.0
    @vy = 0.0
    @angle = -Math::PI / 2.0
    @safe = 2.5
  end

  def update(dt, turn, thrust)
    @angle += turn * TURN * dt
    @thrusting = thrust
    if thrust
      @vx += Math.cos(@angle) * THRUST * dt
      @vy += Math.sin(@angle) * THRUST * dt
    end
    @vx -= @vx * DRAG * dt
    @vy -= @vy * DRAG * dt
    @x = wrap(@x + @vx * dt, W)
    @y = wrap(@y + @vy * dt, H)
    @safe -= dt if @safe > 0.0
  end

  def nose_x = @x + Math.cos(@angle) * RADIUS
  def nose_y = @y + Math.sin(@angle) * RADIUS

  def point(dist, turn)
    a = @angle + turn
    Vector2.create(@x + Math.cos(a) * dist, @y + Math.sin(a) * dist)
  end

  def draw(t)
    # blink while invulnerable
    return if @safe > 0.0 && (t * 10.0).to_i % 2 == 0
    nose = point(RADIUS * 1.4, 0.0)
    left = point(RADIUS, 2.4)
    right = point(RADIUS, -2.4)
    DrawLineV(nose, left, RAYWHITE)
    DrawLineV(nose, right, RAYWHITE)
    DrawLineV(left, right, RAYWHITE)
    if @thrusting && (t * 20.0).to_i % 2 == 0
      DrawLineV(point(RADIUS * 0.8, 2.8), point(RADIUS * 1.6, Math::PI), ORANGE)
      DrawLineV(point(RADIUS * 0.8, -2.8), point(RADIUS * 1.6, Math::PI), ORANGE)
    end
  end
end

class Bullet
  SPEED = 480.0
  LIFE = 0.9

  attr_reader :x, :y, :life

  def initialize(x, y, angle)
    @x = x
    @y = y
    @vx = Math.cos(angle) * SPEED
    @vy = Math.sin(angle) * SPEED
    @life = LIFE
  end

  def update(dt)
    @x = wrap(@x + @vx * dt, W)
    @y = wrap(@y + @vy * dt, H)
    @life -= dt
  end

  def spend
    @life = 0.0
  end

  def draw
    DrawCircleV(Vector2.create(@x, @y), 2.0, GOLD)
  end
end

class Rock
  CORNERS = 11

  attr_reader :x, :y, :size

  def initialize(x, y, size)
    @x = x
    @y = y
    @size = size
    speed = rnd(30.0, 70.0) + (3 - size) * 30.0
    dir = rnd(0.0, Math::PI * 2.0)
    @vx = Math.cos(dir) * speed
    @vy = Math.sin(dir) * speed
    @angle = 0.0
    @spin = rnd(-1.5, 1.5)
    # a lumpy outline: each corner at its own distance from the middle
    @bumps = []
    CORNERS.times { @bumps << rnd(0.65, 1.2) }
  end

  def radius = @size * 14.0

  def points = 4 - @size

  def update(dt)
    @x = wrap(@x + @vx * dt, W)
    @y = wrap(@y + @vy * dt, H)
    @angle += @spin * dt
  end

  def touches?(x, y, r)
    dx = x - @x
    dy = y - @y
    d = radius + r
    dx * dx + dy * dy < d * d
  end

  def corner(i)
    a = @angle + i * Math::PI * 2.0 / CORNERS
    r = radius * @bumps[i % CORNERS]
    Vector2.create(@x + Math.cos(a) * r, @y + Math.sin(a) * r)
  end

  def draw
    CORNERS.times { |i| DrawLineV(corner(i), corner(i + 1), LIGHTGRAY) }
  end
end

class Spark
  attr_reader :life

  def initialize(x, y)
    @x = x
    @y = y
    dir = rnd(0.0, Math::PI * 2.0)
    speed = rnd(40.0, 160.0)
    @vx = Math.cos(dir) * speed
    @vy = Math.sin(dir) * speed
    @life = rnd(0.3, 0.8)
  end

  def update(dt)
    @x += @vx * dt
    @y += @vy * dt
    @life -= dt
  end

  def draw
    DrawPixelV(Vector2.create(@x, @y), Fade(ORANGE, @life.clamp(0.0, 1.0)))
  end
end

# a wave of big rocks, none of them too close to the middle
def make_wave(count)
  rocks = []
  count.times do
    x = rnd(0.0, W.to_f)
    y = rnd(0.0, H.to_f)
    x = wrap(x + W / 2.0, W) if (x - W / 2.0).abs < 120.0 && (y - H / 2.0).abs < 120.0
    rocks << Rock.new(x, y, 3)
  end
  rocks
end

def burst(sparks, x, y, n)
  n.times { sparks << Spark.new(x, y) }
end

InitWindow(W, H, "zmij: rocks")
SetTargetFPS(60)
SetRandomSeed(11)

ship = Ship.new
bullets = []
sparks = []
wave = 1
rocks = make_wave(wave + 3)
score = 0
lives = 3
cooldown = 0.0
t = 0.0
frame = 0
demo = Zmij.frame_limit > 0

until WindowShouldClose()
  dt = GetFrameTime()
  t += dt
  frame += 1
  playing = lives > 0

  if playing
    turn = 0.0
    turn += 1.0 if IsKeyDown(KEY_RIGHT)
    turn -= 1.0 if IsKeyDown(KEY_LEFT)
    thrust = IsKeyDown(KEY_UP)
    fire = IsKeyDown(KEY_SPACE)
    if demo
      # screenshot runs steer themselves: spin slowly and keep firing
      turn = 0.6
      thrust = frame % 90 < 20
      fire = true
    end
    ship.update(dt, turn, thrust)

    cooldown -= dt
    if fire && cooldown <= 0.0 && bullets.size < 8
      bullets << Bullet.new(ship.nose_x, ship.nose_y, ship.angle)
      cooldown = 0.18
    end

    bullets.each { |b| b.update(dt) }
    rocks.each { |r| r.update(dt) }

    hit = []
    bullets.each do |b|
      rocks.each do |r|
        next if hit.include?(r) || !r.touches?(b.x, b.y, 2.0)
        hit << r
        b.spend
        break
      end
    end
    hit.each do |r|
      score += r.points * 10
      burst(sparks, r.x, r.y, r.size * 6)
      if r.size > 1
        rocks << Rock.new(r.x, r.y, r.size - 1)
        rocks << Rock.new(r.x, r.y, r.size - 1)
      end
    end
    rocks = rocks.reject { |r| hit.include?(r) }
    bullets = bullets.select { |b| b.life > 0.0 }

    if ship.safe <= 0.0 && rocks.any? { |r| r.touches?(ship.x, ship.y, Ship::RADIUS * 0.8) }
      burst(sparks, ship.x, ship.y, 30)
      lives -= 1
      ship.respawn if lives > 0
    end

    if rocks.empty?
      wave += 1
      rocks = make_wave(wave + 3)
      ship.respawn
    end
  elsif IsKeyPressed(KEY_ENTER)
    ship = Ship.new
    bullets = []
    wave = 1
    rocks = make_wave(wave + 3)
    score = 0
    lives = 3
  end

  sparks.each { |s| s.update(dt) }
  sparks = sparks.select { |s| s.life > 0.0 }

  BeginDrawing()
  ClearBackground(Color.from_u8(10, 12, 22, 255))
  rocks.each(&:draw)
  bullets.each(&:draw)
  sparks.each(&:draw)
  ship.draw(t) if lives > 0
  DrawText("score #{score}", 16, 10, 20, RAYWHITE)
  DrawText("wave #{wave}", W / 2 - 30, 10, 20, GRAY)
  DrawText("lives #{lives}", W - 100, 10, 20, RAYWHITE)
  DrawText("Game over - ENTER to retry", 250, H / 2, 24, RED) unless playing
  EndDrawing()

  break if Zmij.done?(frame, "rocks")
end

CloseWindow()
