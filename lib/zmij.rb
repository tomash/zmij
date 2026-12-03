# zmij: the one setup file every game requires. It loads raylib-bindings
# (vendor/raylib-bindings, an ffi-gem binding) against the system raylib, and
# works the same under CRuby (with the ffi gem) and when compiled by Spinel.

if defined?(ZMIJ_STATIC) && ZMIJ_STATIC
  # `spinel -D ZMIJ_STATIC`: the same API, linked statically
  # (tools/gen_static_bindings.rb) -- what a WebAssembly build needs
  require_relative 'raylib_static'
  require_relative 'raylib_static_helper'
else
  require_relative '../vendor/raylib-bindings/lib/raylib'
  Raylib.load_lib(ENV.fetch('RAYLIB_LIB', '/usr/lib/libraylib.so'))
end

# Make raylib's functions and constants callable bare, as in C. Spinel does
# not take a top-level `include` in a required file, so include into Object,
# which means the same thing under CRuby.
class Object
  include Raylib
end

module Zmij
  # `ruby game.rb 120` / `./game 120`: run 120 frames, save a screenshot into
  # shots/, and exit. With no argument a game runs until its window is closed.
  def self.frame_limit = ARGV.empty? ? 0 : ARGV[0].to_i

  def self.done?(frame, name)
    limit = frame_limit
    return false if limit <= 0 || frame < limit
    TakeScreenshot("shots/#{name}.png")
    true
  end
end
