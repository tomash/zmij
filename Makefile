# zmij: every game in games/ runs on CRuby or compiles to a native binary
# with Spinel, from the same source.
#
#   make run GAME=snake       run it on CRuby (needs the ffi gem)
#   make build GAME=snake     compile build/snake with Spinel
#   make play GAME=snake      compile, then run the binary
#   make all                  compile every game
#   make shots                screenshots of every game, on both runtimes
#   make static GAME=snake    compile with the statically linked bindings
#   make web GAME=snake       build/web/snake.html for a browser
#                             (spinel --target=wasm32-emscripten, emcc,
#                             RAYLIB_WEB = raylib's PLATFORM_WEB archive)
#   make bindings             regenerate lib/raylib_static.rb

RUBY   ?= ruby
SPINEL ?= spinel
GAME   ?= coins
FRAMES ?= 90
RAYLIB_WEB ?= libraylib.web.a

GAMES := $(basename $(notdir $(wildcard games/*.rb)))
DEPS  := lib/zmij.rb $(wildcard vendor/raylib-bindings/lib/*.rb)

.PHONY: all run build play shots static web serve bindings clean

all: $(addprefix build/,$(GAMES))

build/%: games/%.rb $(DEPS)
	@mkdir -p build
	$(SPINEL) $< -o $@

run:
	$(RUBY) games/$(GAME).rb

build: build/$(GAME)

play: build/$(GAME)
	./build/$(GAME)

shots: all
	@mkdir -p shots
	@for g in $(GAMES); do \
	  $(RUBY) games/$$g.rb $(FRAMES) >/dev/null 2>&1 && mv shots/$$g.png shots/$$g.cruby.png; \
	  ./build/$$g $(FRAMES) >/dev/null 2>&1 && mv shots/$$g.png shots/$$g.spinel.png; \
	  echo "$$g: shots/$$g.cruby.png shots/$$g.spinel.png"; \
	done

STATIC_DEPS := lib/zmij.rb lib/raylib_static.rb lib/raylib_static_helper.rb

build/%-static: games/%.rb $(STATIC_DEPS)
	@mkdir -p build
	$(SPINEL) -D ZMIJ_STATIC $< -o $@

build/web/%.html: games/%.rb $(STATIC_DEPS)
	@mkdir -p build/web
	$(SPINEL) --target=wasm32-emscripten -D ZMIJ_STATIC $< -o $@ \
	  --link $(RAYLIB_WEB) --link -sUSE_GLFW=3 --link -sASYNCIFY

static: build/$(GAME)-static

web: build/web/$(GAME).html

serve:
	python3 -m http.server 8000 --directory build/web

bindings:
	$(RUBY) tools/gen_static_bindings.rb

clean:
	rm -rf build
