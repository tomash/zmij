# Maze: up/down walk, left/right turn. Find the gold light at the far corner
# of a freshly dug maze, seen in first person, with a map in the corner.
require_relative '../lib/zmij'

W = 800
H = 450
CELLS = 8                 # rooms per side
N = CELLS * 2 + 1         # grid squares per side, walls included
WALL_H = 1.2

# The maze as a flat grid of squares: 1 is wall, 0 is floor. Rooms sit at odd
# coordinates; digging from room to room knocks out the wall between them
# (a depth-first walk with its own stack, no recursion).
def dig
  grid = Array.new(N * N, 1)
  stack = [[1, 1]]
  grid[N + 1] = 0
  until stack.empty?
    x, z = stack.last
    ways = []
    [[2, 0], [-2, 0], [0, 2], [0, -2]].each do |dx, dz|
      nx = x + dx
      nz = z + dz
      ways << [dx, dz] if nx > 0 && nx < N - 1 && nz > 0 && nz < N - 1 && grid[nz * N + nx] == 1
    end
    if ways.empty?
      stack.pop
    else
      dx, dz = ways[GetRandomValue(0, ways.size - 1)]
      grid[(z + dz / 2) * N + x + dx / 2] = 0
      grid[(z + dz) * N + x + dx] = 0
      stack << [x + dx, z + dz]
    end
  end
  grid
end

def wall?(grid, x, z)
  gx = x.floor
  gz = z.floor
  return true if gx < 0 || gz < 0 || gx >= N || gz >= N
  grid[gz * N + gx] == 1
end

# the squares from start to goal, by breadth-first search: the screenshot
# run walks it
def route(grid, from, to)
  came = Array.new(N * N, -1)
  came[from] = from
  queue = [from]
  until queue.empty?
    at = queue.shift
    break if at == to
    [1, -1, N, -N].each do |step|
      nxt = at + step
      next if grid[nxt] == 1 || came[nxt] >= 0
      came[nxt] = at
      queue << nxt
    end
  end
  path = [to]
  path.unshift(came[path.first]) while path.first != from
  path
end

class Player
  RADIUS = 0.2
  SPEED = 2.2
  TURN = 2.4

  attr_reader :x, :z, :angle

  def initialize
    @x = 1.5
    @z = 1.5
    @angle = 0.0
  end

  def update(dt, grid, walk, turn)
    @angle += turn * TURN * dt
    step = walk * SPEED * dt
    nx = @x + Math.cos(@angle) * step
    nz = @z + Math.sin(@angle) * step
    # each axis on its own, so walking into a wall slides along it
    @x = nx unless blocked?(grid, nx, @z)
    @z = nz unless blocked?(grid, @x, nz)
  end

  def blocked?(grid, x, z)
    wall?(grid, x - RADIUS, z - RADIUS) || wall?(grid, x + RADIUS, z - RADIUS) ||
      wall?(grid, x - RADIUS, z + RADIUS) || wall?(grid, x + RADIUS, z + RADIUS)
  end

  # turn toward a point and walk once roughly facing it (the screenshot run)
  def steer(tx, tz)
    want = Math.atan2(tz - @z, tx - @x)
    diff = want - @angle
    diff -= Math::PI * 2.0 while diff > Math::PI
    diff += Math::PI * 2.0 while diff < -Math::PI
    [diff.abs < 0.4 ? 1.0 : 0.0, diff.clamp(-1.0, 1.0)]
  end
end

# a wall square's middle, made once: the walls never move
def wall_spots(grid)
  spots = []
  N.times do |z|
    N.times do |x|
      spots << Vector3.create(x + 0.5, WALL_H / 2.0, z + 0.5) if grid[z * N + x] == 1
    end
  end
  spots
end

# walls darken with distance: a few shades, made once
SHADES = []
12.times do |i|
  k = 1.0 - i / 13.0
  SHADES << Color.from_u8((150 * k).to_i, (120 * k).to_i, (170 * k).to_i, 255)
end
EDGE = Color.from_u8(40, 30, 50, 255)

InitWindow(W, H, "zmij: maze")
SetTargetFPS(60)
SetRandomSeed(3)

grid = dig
spots = wall_spots(grid)
goal = (N - 2) * N + (N - 2)
player = Player.new
path = route(grid, N + 1, goal)

camera = Camera3D.new
camera.up = Vector3.create(0.0, 1.0, 0.0)
camera.fovy = 70.0
camera.projection = CAMERA_PERSPECTIVE
eye = Vector3.create(0.0, 0.0, 0.0)
look = Vector3.create(0.0, 0.0, 0.0)
light = Vector3.create(N - 1.5, 0.6, N - 1.5)
cube = Vector3.create(1.0, WALL_H, 1.0)
edges = Vector3.create(1.004, WALL_H + 0.004, 1.004)  # just outside the faces, so they show
floor_mid = Vector3.create(N / 2.0, 0.0, N / 2.0)
floor_size = Vector2.create(N.to_f, N.to_f)

t = 0.0
time = 0.0
won = false
frame = 0
demo = Zmij.frame_limit > 0

until WindowShouldClose()
  dt = GetFrameTime()
  t += dt
  frame += 1

  if won
    if IsKeyPressed(KEY_ENTER)
      grid = dig
      spots = wall_spots(grid)
      player = Player.new
      path = route(grid, N + 1, goal)
      time = 0.0
      won = false
    end
  else
    time += dt
    walk = 0.0
    walk += 1.0 if IsKeyDown(KEY_UP) || IsKeyDown(KEY_W)
    walk -= 1.0 if IsKeyDown(KEY_DOWN) || IsKeyDown(KEY_S)
    turn = 0.0
    turn += 1.0 if IsKeyDown(KEY_RIGHT) || IsKeyDown(KEY_D)
    turn -= 1.0 if IsKeyDown(KEY_LEFT) || IsKeyDown(KEY_A)
    if demo
      here = player.z.floor * N + player.x.floor
      i = path.index(here)
      nxt = i && i + 1 < path.size ? path[i + 1] : goal
      walk, turn = player.steer(nxt % N + 0.5, nxt / N + 0.5)
    end
    player.update(dt, grid, walk, turn)
    won = player.x.floor == goal % N && player.z.floor == goal / N
  end

  eye.set(player.x, 0.6, player.z)
  look.set(player.x + Math.cos(player.angle), 0.6, player.z + Math.sin(player.angle))
  camera.position = eye
  camera.target = look
  light.y = 0.6 + Math.sin(t * 3.0) * 0.08

  BeginDrawing()
  ClearBackground(Color.from_u8(12, 10, 18, 255))
  BeginMode3D(camera)
  DrawPlane(floor_mid, floor_size, Color.from_u8(36, 32, 44, 255))
  spots.each do |s|
    dx = s.x - player.x
    dz = s.z - player.z
    shade = Math.sqrt(dx * dx + dz * dz).to_i
    next if shade >= SHADES.size + 4
    DrawCubeV(s, cube, SHADES[[shade, SHADES.size - 1].min])
    DrawCubeWiresV(s, edges, EDGE)
  end
  DrawSphere(light, 0.18, GOLD)
  DrawSphereWires(light, 0.26, 8, 8, Fade(YELLOW, 0.5))
  EndMode3D()

  # the map: walls, the goal, and where you stand
  m = 6
  mx = W - N * m - 12
  my = 12
  DrawRectangle(mx - 4, my - 4, N * m + 8, N * m + 8, Fade(BLACK, 0.6))
  N.times do |z|
    N.times do |x|
      DrawRectangle(mx + x * m, my + z * m, m, m, Fade(SHADES[0], 0.8)) if grid[z * N + x] == 1
    end
  end
  DrawRectangle(mx + (goal % N) * m, my + (goal / N) * m, m, m, GOLD)
  px = mx + (player.x * m).to_i
  pz = my + (player.z * m).to_i
  DrawCircle(px, pz, 3.0, LIME)
  DrawLine(px, pz, px + (Math.cos(player.angle) * 8.0).to_i, pz + (Math.sin(player.angle) * 8.0).to_i, LIME)

  DrawText("#{(time * 10.0).to_i / 10.0} s", 16, 10, 20, RAYWHITE)
  if won
    DrawRectangle(0, H / 2 - 30, W, 60, Fade(BLACK, 0.7))
    DrawText("Out in #{(time * 10.0).to_i / 10.0} s - ENTER for a new maze", 190, H / 2 - 12, 24, GOLD)
  end
  EndDrawing()

  break if Zmij.done?(frame, "maze")
end

CloseWindow()
