# Generates lib/raylib_static.rb: raylib-bindings' raylib API (vendor/
# raylib-bindings/lib/raylib_main.rb) as Spinel-native FFI declarations, linked
# statically instead of looked up at run time. That is what a build without
# dlopen needs -- WebAssembly (spinel --target=wasm32-emscripten) -- and the
# game code does not change: the same Raylib module, struct classes with the
# same accessors, the same bare function calls.
#
#   ruby tools/gen_static_bindings.rb
#
# raylib-bindings' FFI::Struct classes become Ruby classes holding the
# pointer of an `ffi_struct` (Name.new, #ptr, field readers and writers);
# its attach_function entries become an `ffi_func` in RaylibC plus a wrapper
# in Raylib that passes a struct argument's pointer and wraps a struct answer.
# A struct field inside a struct is flattened when that is layout-safe (see
# below); reading it answers a copy, so `cam.position = v` works and
# `cam.position.x = 1` does not. Left out, with the reason in the output:
# structs with array fields or with a struct field holding pointers (Sound,
# Music, Material, ...) and the functions taking or answering them,
# callbacks, and variadic functions.

SRC = File.expand_path('../vendor/raylib-bindings/lib/raylib_main.rb', __dir__)
OUT = File.expand_path('../lib/raylib_static.rb', __dir__)

src = File.read(SRC)

SCALAR = {
  ':int' => :int, ':uint' => :uint32, ':float' => :float, ':double' => :double,
  ':bool' => :bool, ':uchar' => :uint8, ':char' => :int8, ':short' => :int16,
  ':ushort' => :uint16, ':long' => :long, ':ulong' => :long, ':pointer' => :ptr,
  ':void' => :void,
}.freeze

# typedef :int, :KeyboardKey and friends: enum names that are ints
typedefs = {}
src.scan(/^\s*typedef :(\w+), :(\w+)/) { |base, name| typedefs[":#{name}"] = ":#{base}" }
def resolve(type, typedefs)
  type = typedefs[type] while typedefs.key?(type)
  type
end

# constants: enum values and defines, `NAME = <literal>` at module level
consts = src.scan(/^  ([A-Z][A-Z0-9_]*) = (-?\d+|0x\h+|"[^"]*")\s*(?:#.*)?$/)

# struct aliases: `Texture2D = Texture`, also usable as field types
alias_of = src.scan(/^  (\w+) = ([A-Z]\w+)\s*$/).to_h

# structs: class Name < FFI::Struct ... layout( :field, :type, ... ). A field
# may be another struct whose fields are all 4 bytes wide, down to the last
# one (Camera3D's Vector3s, RenderTexture's Textures): it is declared
# flattened, `position_x` and so on, which is the same memory layout on every
# ABI -- no padding inside or after it -- since spinel's ffi_struct takes only
# scalar fields.
FOUR = %i[int uint32 float].freeze
structs = {}      # name => [[field, scalar]] or [[field, :struct, Type]]
leaves = {}       # name => [[flat_name, scalar]], what ffi_struct declares
skipped_structs = {}
src.scan(/^  class (\w+) < FFI::(?:Struct|Union)\n\s*layout\((.*?)\n\s*\)/m) do |name, body|
  lines = body.lines.map(&:strip).reject { |l| l.empty? || l.start_with?('#') }
  fields = body.scan(/^\s*:(\w+),\s*([^,#\n\[]+?),?\s*(?:#.*)?$/).map { |f, t| [f, t.strip] }
  bad = nil
  spec = fields.map do |f, t|
    r = resolve(t, typedefs)
    base = alias_of.fetch(t, t)
    if SCALAR.key?(r) then [f, SCALAR[r]]
    elsif leaves.key?(base) && leaves[base].all? { |_, s| FOUR.include?(s) } then [f, :struct, base]
    else
      bad ||= [f, leaves.key?(base) ? "#{t}, not all 4-byte fields" : t]
      nil
    end
  end
  bad ||= [lines.find { |l| l.include?('[') }[/:(\w+)/, 1], 'an array'] if fields.size != lines.size
  if bad || src.include?("class #{name} < FFI::Union")
    skipped_structs[name] = bad ? "field #{bad[0]} is #{bad[1]}" : 'a union'
  else
    structs[name] = spec
    leaves[name] = spec.flat_map { |f, s, t| s == :struct ? leaves[t].map { |lf, ls| ["#{f}_#{lf}", ls] } : [[f, s]] }
  end
end
aliases = alias_of.select { |a, b| structs.key?(b) || skipped_structs.key?(b) }.to_a
aliases.each { |a, b| structs[a] = structs[b] if structs.key?(b) }

# functions: the attach entries, with the C types from their @param comments
funcs = []
skipped_funcs = []
src.scan(/((?:^\s*#.*\n)+)\s*\[:(\w+), :(\w+), \[(.*?)\], ([^\]\n]+?)\],?\n/) do |doc, rname, cname, args, ret|
  ctypes = doc.scan(/@param \w+ \[([^\]]+)\]/).flatten
  ret_ctype = doc[/@return \[([^\]]+)\]/, 1]
  arg_types = args.split(',').map(&:strip)
  why = nil
  conv = lambda do |t, ctype|
    if (m = t.match(/\A(\w+)\.by_value\z/))
      structs.key?(m[1]) ? [:struct, m[1]] : (why ||= "#{m[1]} (#{skipped_structs[m[1]] || 'unknown'})"; nil)
    elsif t.match?(/\A\w+\.ptr\z/) then [:ptr]
    else
      r = resolve(t, typedefs)
      if r == ':varargs' then why ||= 'variadic'; nil
      elsif !SCALAR.key?(r) then why ||= "#{t} (a callback or unknown type)"; nil
      elsif SCALAR[r] == :ptr && ctype&.match?(/\Aconst char \*\z|\Achar \*\z/) then [:str]
      else [SCALAR[r]]
      end
    end
  end
  cargs = arg_types.each_with_index.map { |t, i| conv.call(t, ctypes[i]) }
  cret = conv.call(ret.strip, ret_ctype)
  if why
    skipped_funcs << [cname, why]
  else
    funcs << [rname, cname, cargs, cret]
  end
end

base_of = aliases.to_h
spec = ->(c) { c[0] == :struct ? ":#{base_of.fetch(c[1], c[1])}" : ":#{c[0]}" }
out = +''
out << <<~RUBY
  # GENERATED by tools/gen_static_bindings.rb from raylib-bindings'
  # lib/raylib_main.rb -- do not edit. Spinel-native, statically linked raylib
  # bindings with raylib-bindings' surface; lib/zmij.rb loads this file when
  # compiling with `spinel -D ZMIJ_STATIC` (needed for wasm32-emscripten).
  # #{funcs.size} functions, #{structs.size - aliases.size} structs; left out: #{skipped_funcs.size} functions, #{skipped_structs.size} structs (listed at the end).

  module RaylibC
    ffi_lib "raylib"

RUBY
(structs.keys - aliases.map(&:first)).each do |name|
  fields = leaves[name].map { |f, t| "[:#{f}, :#{t}]" }.join(', ')
  out << "  ffi_struct :#{name}, [#{fields}]\n"
end
out << "\n"
funcs.each do |_, cname, cargs, cret|
  # (the rename form: a Raylib wrapper of the C function's own name beside an
  # ffi_func of that name trips spinel's bare-call binding of ffi_func names)
  out << "  attach_function :c_#{cname}, :#{cname}, [#{cargs.map(&spec).join(', ')}], #{spec.(cret)}\n"
end
out << "end\n\nmodule Raylib\n"
consts.each { |n, v| out << "  #{n} = #{v}\n" }
out << "\n"
(structs.keys - aliases.map(&:first)).each do |name|
  out << "  class #{name}\n"
  out << "    attr_reader :ptr\n\n"
  out << "    def initialize(ptr = RaylibC.#{name}_new) = @ptr = ptr\n"
  out << "    def self.wrap(ptr) = new(ptr)\n"
  structs[name].each do |f, s, t|
    if s == :struct
      # a flattened struct field reads as a copy and is written field by field
      sub = leaves[t].map { |lf, _| [lf, "#{f}_#{lf}"] }
      out << "    def #{f}\n      v = #{t}.new\n"
      sub.each { |lf, flat| out << "      RaylibC.#{t}_set_#{lf}(v.ptr, RaylibC.#{name}_get_#{flat}(@ptr))\n" }
      out << "      v\n    end\n"
      out << "    def #{f}=(v)\n"
      sub.each { |lf, flat| out << "      RaylibC.#{name}_set_#{flat}(@ptr, RaylibC.#{t}_get_#{lf}(v.ptr))\n" }
      out << "    end\n"
    else
      out << "    def #{f} = RaylibC.#{name}_get_#{f}(@ptr)\n"
      out << "    def #{f}=(v) RaylibC.#{name}_set_#{f}(@ptr, v) end\n"
    end
  end
  out << "  end\n\n"
end
aliases.each { |a, b| out << "  #{a} = #{b}\n" if structs.key?(b) }
out << "\n"
funcs.each do |rname, cname, cargs, cret|
  params = cargs.each_index.map { |i| "a#{i}" }
  call_args = cargs.each_with_index.map { |c, i| c[0] == :struct ? "a#{i}.ptr" : "a#{i}" }
  call = "RaylibC.c_#{cname}(#{call_args.join(', ')})"
  call = "#{cret[1]}.wrap(#{call})" if cret[0] == :struct
  out << "  def #{rname}(#{params.join(', ')}) = #{call}\n"
end
out << "end\n\n"
out << "# Left out:\n"
skipped_structs.each { |n, why| out << "#   struct #{n}: #{why}\n" }
skipped_funcs.each { |n, why| out << "#   #{n}: #{why}\n" }

File.write(OUT, out)
puts "#{OUT}: #{funcs.size} functions, #{structs.size} structs; skipped #{skipped_funcs.size} functions, #{skipped_structs.size} structs"
