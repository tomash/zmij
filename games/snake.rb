# Snake: arrow keys steer, eat the apples, don't bite yourself.
require_relative '../lib/zmij'

CELL = 20
COLS = 40
ROWS = 21
TOP = 30
W = COLS * CELL
H = ROWS * CELL + TOP
STEP_TIME = 0.09

class Cell
  attr_reader :x, :y

  def initialize(x, y)
    @x = x
    @y = y
  end

  def ==(other) = @x == other.x && @y == other.y
end

class Snake
  attr_reader :body

  def initialize
    @body = [Cell.new(10, 10), Cell.new(9, 10), Cell.new(8, 10)]
    @dx = 1
    @dy = 0
    @next_dx = 1
    @next_dy = 0
    @grow = 0
  end

  def steer
    if IsKeyPressed(KEY_RIGHT) && @dx == 0
      @next_dx = 1
      @next_dy = 0
    elsif IsKeyPressed(KEY_LEFT) && @dx == 0
      @next_dx = -1
      @next_dy = 0
    elsif IsKeyPressed(KEY_DOWN) && @dy == 0
      @next_dx = 0
      @next_dy = 1
    elsif IsKeyPressed(KEY_UP) && @dy == 0
      @next_dx = 0
      @next_dy = -1
    end
  end

  def head = @body[0]

  # one step ahead; false when the snake runs into itself
  def step
    @dx = @next_dx
    @dy = @next_dy
    nx = (head.x + @dx) % COLS
    ny = (head.y + @dy) % ROWS
    moved = Cell.new(nx, ny)
    return false if @body.any? { |c| c == moved }
    @body.unshift(moved)
    if @grow > 0
      @grow -= 1
    else
      @body.pop
    end
    true
  end

  def grow(n)
    @grow += n
  end

  def occupies?(cell) = @body.any? { |c| c == cell }

  def draw
    @body.each_with_index do |c, i|
      color = i == 0 ? GREEN : DARKGREEN
      DrawRectangle(c.x * CELL + 1, TOP + c.y * CELL + 1, CELL - 2, CELL - 2, color)
    end
  end
end

def place_apple(snake)
  loop do
    cell = Cell.new(GetRandomValue(0, COLS - 1), GetRandomValue(0, ROWS - 1))
    return cell unless snake.occupies?(cell)
  end
end

InitWindow(W, H, "zmij: snake")
SetTargetFPS(60)
SetRandomSeed(7)

snake = Snake.new
apple = place_apple(snake)
alive = true
score = 0
timer = 0.0
frame = 0

until WindowShouldClose()
  frame += 1
  if alive
    snake.steer
    timer += GetFrameTime()
    while timer >= STEP_TIME
      timer -= STEP_TIME
      alive = snake.step
      break unless alive
      if snake.head == apple
        score += 1
        snake.grow(3)
        apple = place_apple(snake)
      end
    end
  elsif IsKeyPressed(KEY_ENTER)
    snake = Snake.new
    apple = place_apple(snake)
    alive = true
    score = 0
  end

  BeginDrawing()
  ClearBackground(Color.from_u8(16, 22, 18, 255))
  DrawRectangle(0, 0, W, TOP, Color.from_u8(30, 40, 32, 255))
  DrawCircle(apple.x * CELL + CELL / 2, TOP + apple.y * CELL + CELL / 2, CELL / 2.0 - 2, RED)
  snake.draw
  DrawText("apples #{score}", 10, 6, 20, RAYWHITE)
  DrawText("Ouch! ENTER to restart", W / 2 - 140, H / 2, 24, RAYWHITE) unless alive
  EndDrawing()

  break if Zmij.done?(frame, "snake")
end

CloseWindow()
