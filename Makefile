# zmij: every game in games/ runs on CRuby or compiles to a native binary
# with Spinel, from the same source.
#
#   make run GAME=snake       run it on CRuby (needs the ffi gem)
#   make build GAME=snake     compile build/snake with Spinel
#   make play GAME=snake      compile, then run the binary
#   make all                  compile every game
#   make shots                screenshots of every game, on both runtimes

RUBY   ?= ruby
SPINEL ?= spinel
GAME   ?= coins
FRAMES ?= 90

GAMES := $(basename $(notdir $(wildcard games/*.rb)))
DEPS  := lib/zmij.rb $(wildcard vendor/raylib-bindings/lib/*.rb)

.PHONY: all run build play shots clean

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

clean:
	rm -rf build
