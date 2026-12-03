# Coins: arrow keys move, collect every coin before the clock runs out.
require_relative '../lib/zmij'

W = 800
H = 450
ROUND_TIME = 20.0

class Player
  SIZE = 28.0
  SPEED = 280.0

  attr_reader :rect

  def initialize
    @rect = Rectangle.create(W / 2.0, H / 2.0, SIZE, SIZE)
  end

  def update(dt)
    dx = 0.0
    dy = 0.0
    dx += 1.0 if IsKeyDown(KEY_RIGHT)
    dx -= 1.0 if IsKeyDown(KEY_LEFT)
    dy += 1.0 if IsKeyDown(KEY_DOWN)
    dy -= 1.0 if IsKeyDown(KEY_UP)
    @rect.x = (@rect.x + dx * SPEED * dt).clamp(0.0, W - SIZE)
    @rect.y = (@rect.y + dy * SPEED * dt).clamp(40.0, H - SIZE)
  end

  def draw
    DrawRectangleRec(@rect, SKYBLUE)
  end
end

class Coin
  SIZE = 14.0

  attr_reader :rect, :taken

  def initialize(x, y)
    @rect = Rectangle.create(x, y, SIZE, SIZE)
    @taken = false
    @phase = x * 0.05
  end

  def take
    @taken = true
  end

  def draw(t)
    return if @taken
    r = SIZE / 2.0 * (0.75 + 0.25 * Math.sin(t * 6.0 + @phase))
    DrawCircleV(Vector2.create(@rect.x + SIZE / 2.0, @rect.y + SIZE / 2.0), r, GOLD)
  end
end

def make_coins
  coins = []
  12.times do |i|
    coins << Coin.new(60.0 + (i % 6) * 125.0, 90.0 + (i / 6) * 180.0 + (i % 2) * 60.0)
  end
  coins
end

InitWindow(W, H, "zmij: coins")
SetTargetFPS(60)

player = Player.new
coins = make_coins
score = 0
time_left = ROUND_TIME
frame = 0

until WindowShouldClose()
  dt = GetFrameTime()
  frame += 1
  if time_left > 0 && score < coins.size
    time_left -= dt
    player.update(dt)
    coins.each do |coin|
      next if coin.taken
      if CheckCollisionRecs(player.rect, coin.rect)
        coin.take
        score += 1
      end
    end
  elsif IsKeyPressed(KEY_ENTER)
    coins = make_coins
    score = 0
    time_left = ROUND_TIME
  end

  BeginDrawing()
  ClearBackground(Color.from_u8(24, 26, 38, 255))
  t = GetTime()
  coins.each { |coin| coin.draw(t) }
  player.draw
  DrawText("coins #{score}/#{coins.size}", 16, 12, 20, RAYWHITE)
  DrawText("time #{time_left.ceil}", W - 110, 12, 20, time_left < 5 ? RED : RAYWHITE)
  if score == coins.size
    DrawText("All collected! ENTER to play again", 190, H / 2 - 10, 24, GOLD)
  elsif time_left <= 0
    DrawText("Out of time - ENTER to retry", 230, H / 2 - 10, 24, RED)
  end
  EndDrawing()

  break if Zmij.done?(frame, "coins")
end

CloseWindow()
