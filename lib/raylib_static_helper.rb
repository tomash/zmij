# The part of raylib-bindings' lib/raylib_helper.rb that the static bindings
# (lib/raylib_static.rb) need to offer the same surface: struct constructors
# and setters, and the named colors.

module Raylib
  class Color
    def self.from_u8(r = 0, g = 0, b = 0, a = 255) = Color.new.set(r, g, b, a)
    def self.from_u32(rgba = 255) = Color.new.set_u32(rgba)

    def set(r, g, b, a)
      self.r = r
      self.g = g
      self.b = b
      self.a = a
      self
    end

    def set_u32(rgba)
      set((rgba >> 24) & 0xFF, (rgba >> 16) & 0xFF, (rgba >> 8) & 0xFF, rgba & 0xFF)
    end

    def copy(other) = set(other.r, other.g, other.b, other.a)
  end

  class Vector2
    def self.create(x = 0, y = 0) = Vector2.new.set(x, y)

    def set(x, y)
      self.x = x
      self.y = y
      self
    end
  end

  class Vector3
    def self.create(x = 0, y = 0, z = 0) = Vector3.new.set(x, y, z)

    def set(x, y, z)
      self.x = x
      self.y = y
      self.z = z
      self
    end
  end

  class Vector4
    def self.create(x = 0, y = 0, z = 0, w = 0) = Vector4.new.set(x, y, z, w)

    def set(x, y, z, w)
      self.x = x
      self.y = y
      self.z = z
      self.w = w
      self
    end
  end

  class Rectangle
    def self.create(x = 0, y = 0, width = 0, height = 0) = Rectangle.new.set(x, y, width, height)

    def set(x, y, width, height)
      self.x = x
      self.y = y
      self.width = width
      self.height = height
      self
    end
  end

  LIGHTGRAY  = Color.from_u8(200, 200, 200, 255)
  GRAY       = Color.from_u8(130, 130, 130, 255)
  DARKGRAY   = Color.from_u8(80, 80, 80, 255)
  YELLOW     = Color.from_u8(253, 249, 0, 255)
  GOLD       = Color.from_u8(255, 203, 0, 255)
  ORANGE     = Color.from_u8(255, 161, 0, 255)
  PINK       = Color.from_u8(255, 109, 194, 255)
  RED        = Color.from_u8(230, 41, 55, 255)
  MAROON     = Color.from_u8(190, 33, 55, 255)
  GREEN      = Color.from_u8(0, 228, 48, 255)
  LIME       = Color.from_u8(0, 158, 47, 255)
  DARKGREEN  = Color.from_u8(0, 117, 44, 255)
  SKYBLUE    = Color.from_u8(102, 191, 255, 255)
  BLUE       = Color.from_u8(0, 121, 241, 255)
  DARKBLUE   = Color.from_u8(0, 82, 172, 255)
  PURPLE     = Color.from_u8(200, 122, 255, 255)
  VIOLET     = Color.from_u8(135, 60, 190, 255)
  DARKPURPLE = Color.from_u8(112, 31, 126, 255)
  BEIGE      = Color.from_u8(211, 176, 131, 255)
  BROWN      = Color.from_u8(127, 106, 79, 255)
  DARKBROWN  = Color.from_u8(76, 63, 47, 255)
  WHITE      = Color.from_u8(255, 255, 255, 255)
  BLACK      = Color.from_u8(0, 0, 0, 255)
  BLANK      = Color.from_u8(0, 0, 0, 0)
  MAGENTA    = Color.from_u8(255, 0, 255, 255)
  RAYWHITE   = Color.from_u8(245, 245, 245, 255)
end
