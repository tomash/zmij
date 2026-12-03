# Breakout: left/right move the paddle, SPACE launches the ball.
require_relative '../lib/zmij'

W = 800
H = 450

class Paddle
  WIDTH = 110.0
  HEIGHT = 14.0
  SPEED = 480.0

  attr_reader :rect

  def initialize
    @rect = Rectangle.create((W - WIDTH) / 2.0, H - 40.0, WIDTH, HEIGHT)
  end

  def update(dt)
    dir = 0.0
    dir += 1.0 if IsKeyDown(KEY_RIGHT)
    dir -= 1.0 if IsKeyDown(KEY_LEFT)
    @rect.x = (@rect.x + dir * SPEED * dt).clamp(0.0, W - WIDTH)
  end

  def center_x = @rect.x + WIDTH / 2.0

  def draw
    DrawRectangleRec(@rect, RAYWHITE)
  end
end

class Ball
  RADIUS = 7.0
  SPEED = 340.0

  attr_reader :x, :y, :vx, :vy

  def initialize
    @x = 0.0
    @y = 0.0
    @vx = 0.0
    @vy = 0.0
    @stuck = true
  end

  def stuck? = @stuck

  def launch
    @stuck = false
    @vx = SPEED * 0.6
    @vy = -SPEED * 0.8
  end

  def reset
    @stuck = true
  end

  def update(dt, paddle)
    if @stuck
      @x = paddle.center_x
      @y = paddle.rect.y - RADIUS - 1.0
      return
    end
    @x += @vx * dt
    @y += @vy * dt
    if @x < RADIUS
      @x = RADIUS
      @vx = @vx.abs
    elsif @x > W - RADIUS
      @x = W - RADIUS
      @vx = -@vx.abs
    end
    if @y < RADIUS + 36.0
      @y = RADIUS + 36.0
      @vy = @vy.abs
    end
    r = paddle.rect
    if @vy > 0 && @y + RADIUS >= r.y && @y - RADIUS <= r.y + r.height &&
       @x >= r.x && @x <= r.x + r.width
      # where it hits the paddle steers it
      off = (@x - paddle.center_x) / (Paddle::WIDTH / 2.0)
      @vx = SPEED * off.clamp(-0.9, 0.9)
      @vy = -Math.sqrt(SPEED * SPEED - @vx * @vx)
    end
  end

  def lost? = @y > H + RADIUS

  def bounce_y
    @vy = -@vy
  end

  def draw
    DrawCircleV(Vector2.create(@x, @y), RADIUS, GOLD)
  end
end

class Brick
  WIDTH = 70.0
  HEIGHT = 20.0

  attr_reader :rect, :alive

  def initialize(x, y, color)
    @rect = Rectangle.create(x, y, WIDTH, HEIGHT)
    @color = color
    @alive = true
  end

  def hit?(ball)
    return false unless @alive
    r = @rect
    return false unless ball.x + Ball::RADIUS >= r.x && ball.x - Ball::RADIUS <= r.x + r.width &&
                        ball.y + Ball::RADIUS >= r.y && ball.y - Ball::RADIUS <= r.y + r.height
    @alive = false
    true
  end

  def draw
    DrawRectangleRec(@rect, @color) if @alive
  end
end

ROW_COLORS = [RED, ORANGE, GOLD, LIME, SKYBLUE]

def make_bricks
  bricks = []
  ROW_COLORS.each_with_index do |color, row|
    10.times do |col|
      bricks << Brick.new(15.0 + col * (Brick::WIDTH + 7.0), 60.0 + row * (Brick::HEIGHT + 6.0), color)
    end
  end
  bricks
end

InitWindow(W, H, "zmij: breakout")
SetTargetFPS(60)

paddle = Paddle.new
ball = Ball.new
bricks = make_bricks
score = 0
lives = 3
frame = 0

until WindowShouldClose()
  dt = GetFrameTime()
  frame += 1
  playing = lives > 0 && score < bricks.size

  if playing
    paddle.update(dt)
    ball.launch if ball.stuck? && (IsKeyPressed(KEY_SPACE) || Zmij.frame_limit > 0)
    ball.update(dt, paddle)
    bricks.each do |brick|
      if brick.hit?(ball)
        ball.bounce_y
        score += 1
        break
      end
    end
    if ball.lost?
      lives -= 1
      ball.reset
    end
  elsif IsKeyPressed(KEY_ENTER)
    bricks = make_bricks
    score = 0
    lives = 3
    ball.reset
  end

  BeginDrawing()
  ClearBackground(Color.from_u8(18, 20, 30, 255))
  bricks.each(&:draw)
  paddle.draw
  ball.draw
  DrawText("score #{score}", 16, 10, 20, RAYWHITE)
  DrawText("lives #{lives}", W - 100, 10, 20, RAYWHITE)
  DrawText("SPACE to launch", W / 2 - 80, H - 22, 16, GRAY) if playing && ball.stuck?
  if score == bricks.size
    DrawText("Cleared! ENTER for another round", 210, H / 2, 24, GOLD)
  elsif lives == 0
    DrawText("Game over - ENTER to retry", 250, H / 2, 24, RED)
  end
  EndDrawing()

  break if Zmij.done?(frame, "breakout")
end

CloseWindow()
