#!/usr/bin/env bash
# In-game check for Create: Hypertube: a straight run of hypertubes between two
# entrances carries every living traveller the jar's default list allows along
# it at the jar's speed.
#
# STATUS (2026-12-18, slice 3, pin `7ec3f5b`): the mod is compiled into the game
# by the pin launcher's `native-build`, which the hosted workflow runs
# (`ports/tools/gh-slice.sh prepare/dispatch/mirror create_hypertube` on
# `test/github-actions-create_hypertube`), so `GAME=` and `CTL=` point at that
# build's exported pair, and there is no `--dev-mod`: the package carries its
# own `assets/` and `data/`.
#
# The arena is The End's void at x=200 (away from the central island, its dragon
# egg and the ambient item entities of a generated level), floor y=100, blocks
# at y=101, runs along +X.
#
# Default run:
#  A  the entrance smells the player in the cell behind its mouth, and the ride
#     moves them +X at the jar's 0.5 blocks a tick (measured against the game's
#     own tick counter on the straight part of the run);
#  B  the ride ends 1.5 blocks past the far entrance's centre, level with it;
#  C  control: an entrance whose mouth faces air moves nobody;
#  D  control: a lone tube with no entrance moves nobody;
#  E  a solid wall in the run stops it: the traveller never reaches the far
#     entrance;
#  F  a placed entrance takes the face its placer looks along
#     (`create_hypertube:hypertube_entrance[facing=east,open=false]`);
#  G  a placed tube takes its axis from the tube beside it, and that tube's
#     state is worked out again (`east_west=true, connected=true` on both);
#  H  slice 2: a villager (not a player) is pulled from the same mouth cell and
#     rides the same run to the same 1.5-blocks-past exit;
#  I  slice 2 control: a dropped item in a mouth cell is not a traveller and
#     does not move — the jar pulls `LivingEntity` only;
#  K  slice 2: a wither in a mouth cell does not move — the jar's default
#     `BLACKLIST` names `minecraft:wither`;
#  L  both carried recipes are crafted in a real crafting table (the tube's
#     `BGB/GG/BGB` -> 16, the entrance's tube/iron/hopper -> 1) with their
#     ingredients consumed, and a wrong pattern leaves the result empty;
#  M  both blocks broken in survival drop one of themselves — the carried loot
#     tables, whose two shapes 26.3's own tables never use;
#  J  slice 2: a player holding sneak is not pulled, and the same player
#     standing (sneak released) is: the jar's `isShiftKeyDown` refusal.
#  O  slice 4: an L run (six tubes east, a corner tube, six tubes south, a far
#     entrance facing north) follows the corner and arrives 1.5 past the far
#     entrance's centre on the far axis;
#  P  control: with the corner tube removed the run ends at the corner and never
#     reaches the far entrance.
#  Q  the entity-list config: relaunched with `entityListMode = "WHITELIST"` and
#     only `minecraft:villager` listed, the villager in a mouth is pulled while a
#     cow in another mouth stays put (the default BLACKLIST would carry both);
#  R  the `traveller_entities` tag: relaunched with
#     `entityListMode = "TAG_WITH_BLACKLIST"` and the villager blacklisted, a cow
#     (in the tag) is pulled while a zombie (not in it) stays, and the
#     blacklisted villager stays too, so the carried data file is what decides.
#  S  suction particles: `/create_hypertube suction` counts the sends the
#     server accepted (the client's particle census does not record a mod's
#     own particles), and it grows while a traveller stands in an entrance's
#     mouth and does not while the mouth is empty. The run is one tube, too
#     short to ride, so the traveller stays in the mouth for the whole window.
#     One frame of the occupied mouth is written to $SHOT_DIR.
#
# SELFTEST=1 flips B's, H's and O's arrival assertion (they must FAIL), proving the
# scenario can fail; SELFTEST=2 flips only H's, so the traveller leg is the one
# shown able to fail; SELFTEST=3 flips only Q's cow must-stay assertion;
# SELFTEST=4 flips only S's empty-mouth must-stay-silent assertion. The inverted messages carry the hosted workflow's marker
# (`(selftest, must fail)` for SELFTEST=1, `(selftest: must fail)` for a family),
# so the workflow accepts the non-zero exit only when the inversion was reached.
# NEGATIVE=1 inverts leg I (it expects the item to move, which it must not),
# proving that assertion can fail too. Leg N writes one rendered frame to
# $SHOT_DIR (uploaded as the e2e-shots artifact, read-open locally, never kept).
set -Eeuo pipefail
export LC_ALL=C
[ -z "${CH_DEBUG:-}" ] || set -x

# The port root: on the campaign tree tools/ sits in ports/create_hypertube/tools,
# on the hosted test branch it sits at the repository root (the port is the repo).
CLONE=${CLONE:-$(cd "$(dirname "$0")/.." && pwd)}
PORT=${PORT:-$CLONE}
CTL=${CTL:-}
GAME=${GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/create_hypertube-e2e.sock}
SELFTEST=${SELFTEST:-0}
NEGATIVE=${NEGATIVE:-0}
KEEP=${KEEP:-0}
WORLD=CreateHypertubeE2E
ID=create_hypertube
# The tube's state text as the game prints it: properties in name order.
TUBE_EW="${ID}:hypertube[connected=true,east_west=true,north_south=false,up_down=false]"
# The north/south arm: a corner tube's state (the south tube outranks the west
# one, so only north_south is true - the jar's precedence).
TUBE_NS="${ID}:hypertube[connected=true,east_west=false,north_south=true,up_down=false]"
ENTRANCE_EAST="${ID}:hypertube_entrance[facing=east,open=false]"
ENTRANCE_WEST="${ID}:hypertube_entrance[facing=west,open=false]"
ENTRANCE_NORTH="${ID}:hypertube_entrance[facing=north,open=false]"

# The End arena: floor y=100, blocks at y=101.
X0=200
Y=101
# The jar's speed at the minimum kinetic speed: 0.4333 + 16/240 blocks a tick.
SPEED=0.5
# Run A: entrance, twenty tubes, entrance; 23.6 blocks of path from the mouth,
# 47 ticks at 0.5 a tick — long enough that two samples of the straight part are
# several ticks apart even though one `ctl` round trip is about six.
RUN_TUBES=20
FAR=$((X0 + 1 + RUN_TUBES))          # the far entrance's cell
EXIT_X=$(python3 -c "print($FAR + 0.5 + 1.5)")
PATH_BLOCKS=$(python3 -c "print(round(1.118033988749895 + $RUN_TUBES + 1 + 1.5, 3))")

command -v jq >/dev/null || { echo "missing jq (every assertion parses a ctl reply)" >&2; exit 1; }
[ -x "$CTL" ] || {
    echo "missing the game's horizon-ctl: set CTL=<launcher-built horizon-ctl>." >&2
    echo "Build the pair with: ports/tools/gh-slice.sh prepare (hosted) create_hypertube" >&2
    echo "and read it with:   eval \"\$(ports/tools/hosted workflow env (gh-slice.sh) create_hypertube)\"" >&2
    exit 1
}
[ -x "$GAME" ] || {
    echo "missing a game that carries this mod: set GAME=<launcher-built horizon-client>." >&2
    echo "Build one with: horizon-launcher native-build <port> --instance <instance> --trust-native-code" >&2
    exit 1
}
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }

SCRATCH=$(mktemp -d /tmp/opencode/create_hypertube-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"

ctl() {
    local out
    if ! out=$("$CTL" --socket "$SOCK" "$@" 2>&1); then
        echo "FAIL: ctl $* failed" >&2
        echo "$out" >&2
        return 1
    fi
    printf '%s\n' "$out"
}
fail() { echo "FAIL: $*" >&2; ctl logs --lines 60 >&2 || true; exit 1; }
# The hosted workflow recognises the inversion by this marker: `(selftest, must fail)`
# for the generic SELFTEST=1, `(selftest: must fail)` for a family (SELFTEST=2).
selftest_note() { # selftest_note EXPECTED
    # The marker is the workflow's grep contract: the literal `(selftest, must fail)`
    # (or `(selftest: must fail)` for a family) must appear as one substring, so the
    # closing paren may not move to the end of the sentence.
    case "$SELFTEST" in
        1) echo "(selftest, must fail) expecting $1" ;;
        2|3|4) echo "(selftest: must fail) expecting $1" ;;
    esac
}
on_error() { echo "FAIL: line $1: '$2' exited $?" >&2; ctl logs --lines 40 >&2 || true; }
trap 'on_error "$LINENO" "$BASH_COMMAND"' ERR

cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    if [ "$KEEP" = 1 ]; then
        echo "kept scratch: $SCRATCH" >&2
    else
        rm -rf "$SCRATCH" 2>/dev/null || true
    fi
    # Last line of every run: `check-e2e-logs.py` reads it as the verdict.
    echo "EXIT:$status"
}
trap cleanup EXIT

launch() { # launch [WORLD]
    local world=${1:-$WORLD}
    rm -f "$SOCK"
    cd "$SCRATCH"
    # The launcher builds the mod into the game, so nothing is loaded from a separate
    # content directory. `DEV_MOD=<dir>` is the escape hatch for a content-only probe
    # (a plain `.hmod` folder, as `--dev-mod` always took).
    local args=(--game "$GAME" --world "$world" --seed 20261105 --creative --offscreen
                --wait --resources "$RES")
    if [ -n "${DEV_MOD:-}" ]; then
        args+=(--dev-mod "$DEV_MOD")
    fi
    # `--offscreen`, not `--headless`: leg L opens a crafting-table menu and
    # clicks its grid, and a headless client never opens a screen.
    "$CTL" --socket "$SOCK" launch "${args[@]}" >/dev/null
    ctl wait-ready 120
    ctl wait 40
}

block_state() { ctl block "$1" "$2" "$3" | jq -r '.state // .block // empty'; }

# The player's position and the game's tick counter in one reply.
sample() { ctl state | jq -r '[.player.position[0], .player.position[1], .player.position[2], .ticks] | @tsv'; }

# One mob's or item's position, from the entities the client tracks in lane Z:
# "x y z", or empty when nothing of that type is there. `ctl entities` reports
# a mob as kind `mob` and prints its feet position as `pos`.
mob_pos() { # mob_pos TYPE Z
    ctl entities 48 "$1" | jq -r --argjson z "$2" '
        [.entities[] | select((.pos[2] - $z) < 1.5 and (.pos[2] - $z) > -1.5)]
        | if length == 0 then empty
          else .[0] | "\(.pos[0]) \(.pos[1]) \(.pos[2])" end'
}

# `execute in <dim> run …`: the End, whatever the player's level.
end_cmd() { ctl command "execute in minecraft:the_end run $1" >/dev/null; }

# The End's void at X0: a stone floor, clear air above it, no other entities.
arena() {
    end_cmd "tp @s $X0.5 104 0.5"
    local loaded=false
    for _ in $(seq 1 120); do
        ctl wait 5 >/dev/null
        if [ "$(ctl block "$X0" 100 0 | jq -r '.loaded // false')" = true ]; then
            loaded=true
            break
        fi
    done
    [ "$loaded" = true ] || fail "the End arena chunk never loaded"
    end_cmd "fill $((X0 - 6)) 100 -16 $((X0 + 34)) 100 16 minecraft:stone"
    ctl wait 6 >/dev/null
    end_cmd "fill $((X0 - 6)) 101 -16 $((X0 + 34)) 108 16 minecraft:air"
    ctl wait 6 >/dev/null
    end_cmd "kill @e[type=!player]"
    ctl wait 20 >/dev/null
    [ "$(block_state "$X0" 100 0)" = "minecraft:stone" ] || fail "the arena floor is not stone"
    [ "$(block_state "$X0" 101 0)" = "minecraft:air" ] || fail "the arena air above the floor is not air"
}

# One straight run along +X at z: an entrance facing east, `tubes` tubes, and
# (with `far`) an entrance facing west at the end. The far entrance goes in
# **before** the tubes so a sweep can never catch a half-built run (the near
# entrance alone is too short to ride, and the fill completes the run in one
# command).
build_run() { # build_run Z TUBES [far]
    local z=$1 tubes=$2 far=${3:-yes}
    end_cmd "setblock $X0 $Y $z ${ID}:hypertube_entrance[facing=east,open=false]"
    ctl wait 2 >/dev/null
    if [ "$far" = yes ]; then
        end_cmd "setblock $((X0 + 1 + tubes)) $Y $z ${ID}:hypertube_entrance[facing=west,open=false]"
        ctl wait 2 >/dev/null
    fi
    end_cmd "fill $((X0 + 1)) $Y $z $((X0 + tubes)) $Y $z ${TUBE_EW}"
    ctl wait 2 >/dev/null
    [ "$(block_state "$X0" "$Y" "$z")" = "$ENTRANCE_EAST" ] \
        || fail "the entrance did not place at $X0,$Y,$z (got '$(block_state "$X0" "$Y" "$z")')"
    if [ "$far" = yes ]; then
        [ "$(block_state $((X0 + 1 + tubes)) "$Y" "$z")" = "$ENTRANCE_WEST" ] \
            || fail "the far entrance did not place at $((X0 + 1 + tubes)),$Y,$z (got '$(block_state $((X0 + 1 + tubes)) "$Y" "$z")')"
    fi
    [ "$(block_state $((X0 + 1)) "$Y" "$z")" = "$TUBE_EW" ] \
        || fail "the first tube did not place at $((X0 + 1)),$Y,$z (got '$(block_state $((X0 + 1)) "$Y" "$z")')"
}

# Standing in the cell behind an entrance's mouth, at the mouth's y.
stand_behind() { # stand_behind X Z
    end_cmd "tp @s $(python3 -c "print($1 - 0.5)") $Y $(python3 -c "print($2 + 0.5)")"
    ctl wait 2 >/dev/null
}

pos_of() { echo "$1" | cut -f1; }
z_of() { echo "$1" | cut -f3; }

# Wait until the inventory holds `want` of `item` (a broken block's drop is an item
# entity the player picks up some ticks later), bounded; prints the last count. A
# fixed 20-tick wait read 0 entrance(s) in run 50203580303 while the drop was
# still on the ground.
hold() { # hold ITEM WANT MAX_WAITS
    local item=$1 want=$2 i=0 got=0
    while [ "$i" -lt "$3" ]; do
        got=$(ctl inventory | jq -r --arg k "$item" '.counts[$k] // 0')
        if [ "$got" = "$want" ]; then echo "$got"; return 0; fi
        ctl wait 5 >/dev/null
        i=$((i + 1))
    done
    echo "$got"
}

# Quit the running game and wait for its process: a relaunch while the old one
# still exits races it (a slow runner answered UNREACHABLE on the next launch).
stop_game() {
    ctl quit >/dev/null 2>&1 || true
    for _ in $(seq 1 180); do
        pgrep -f -- "$GAME" >/dev/null 2>&1 || break
        sleep 1
    done
    rm -f "$SOCK"
}

# The port's Server config file, written before a launch: the game's game folder
# is the working directory ($SCRATCH), so its `config/` is $SCRATCH/config (the
# pin's `game_dir()` is `current_dir()`). A Server config loads before each world.
write_config() { # write_config LINE...
    mkdir -p "$SCRATCH/config"
    printf '%s\n' "$@" > "$SCRATCH/config/create_hypertube-server.toml"
    echo "  config: $(tr '\n' ' ' < "$SCRATCH/config/create_hypertube-server.toml")"
}

# Summon a mob standing in the mouth cell of the entrance at (X0, Y, z).
summon_traveller() { # summon_traveller TYPE Z
    end_cmd "summon minecraft:$1 $((X0 - 1)).5 $Y $(python3 -c "print($2 + 0.5)") {NoAI:1b,Silent:1b,Invulnerable:1b,PersistenceRequired:1b}"
}

# Wait until the traveller's x and z stop changing (the ride ended) or a bound is
# hit, and print the last sample. A fixed wait raced the ride on a slow runner
# (run 50202017087 read x=221.88 mid-ride after 24 ticks); condition-based
# waiting has no such margin. Both axes are compared: on a run with a corner x
# stops at the turn while z keeps moving.
settle() { # settle MAX_WAITS
    local last="" cur i=0
    while [ "$i" -lt "$1" ]; do
        cur=$(sample)
        if [ -n "$last" ] && [ "$(pos_of "$cur")" = "$(pos_of "$last")" ] \
            && [ "$(z_of "$cur")" = "$(z_of "$last")" ]; then
            printf '%s\n' "$cur"
            return 0
        fi
        last=$cur
        ctl wait 5 >/dev/null
        i=$((i + 1))
    done
    printf '%s\n' "$last"
}

# Wait (bounded) until the pull has moved the traveller off the mouth's x, then settle.
# A ride refused by the 40-tick re-entry guard would otherwise settle on the mouth
# before it ever starts.
wait_moved_and_settle() { # wait_moved_and_settle MAX_WAITS
    local i=0 cur mx
    while [ "$i" -lt 30 ]; do
        cur=$(sample)
        mx=$(pos_of "$cur")
        if python3 -c "import sys; sys.exit(0 if abs($mx - ($X0 - 0.5)) > 0.1 else 1)"; then
            break
        fi
        ctl wait 10 >/dev/null
        i=$((i + 1))
    done
    settle "$1"
}

echo "== launch (The End arena, the launcher-built game carries the mod) =="
launch
arena

echo "== S: suction particles at an occupied mouth, none at an empty one =="
# The run is one tube: too short to ride, so the traveller stays in the
# mouth. The entrance emits the jar's suction particle from the client tick;
# the readout names the exact type (the census is keyed by engine type) and
# the census counts the created particles.
S_Z=-20
end_cmd "fill $((X0 - 4)) 100 $((S_Z - 2)) $((X0 + 6)) 100 $((S_Z + 2)) minecraft:stone"
end_cmd "setblock $X0 $Y $S_Z ${ENTRANCE_EAST}"
end_cmd "setblock $((X0 + 1)) $Y $S_Z ${TUBE_EW}"
ctl wait 4 >/dev/null
# The engine thins ordinary particles before it creates them, and the
# "minimal" setting drops every one: a particle leg runs at "all", as a player
# watching the suction would. The scratch game's options default to minimal.
ctl options-set particles 0 >/dev/null
ctl wait 2 >/dev/null
# The readout: waits for an answer newer than the one given, so a slow chat
# round trip never returns the previous line (the n= counter names each).
# A timeout is a failure, never the stale line: returning it would move the
# baseline of the next differential (measured: the empty-mouth window compared
# 23 -> 30 after a slow answer).
suction() { # suction LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube particles" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        # messages are newest first: the first match is this command's answer.
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the suction readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
# One named field of a readout line, matched whole: `n=1` is not `seen=1`.
field() { echo "$1" | tr ' ' '\n' | sed -nE "s/^$2=([0-9]+)$/\1/p"; }
n_of() { field "$1" n; }
emitted_of() { field "$1" emitted; }
seen_of() { field "$1" seen; }
made() { ctl status | jq -r ".particles.${1:-smoke} // 0"; }
s0=$(suction 0); s_n=$(n_of "$s0")
m0=$(made)
# Control, for the record and not asserted: a vanilla particle sent by a
# server command is not in the census at this pin (measured 0 -> 0: the host
# player is no LAN guest, so level-particle packets never reach its client),
# which is why the emission is the client's own.
fl0=$(made flame)
ctl command "particle minecraft:flame $((X0 + 1)) $Y $S_Z 0 0 0 1 1" >/dev/null
ctl wait 5 >/dev/null
fl1=$(made flame)
echo "  control: vanilla flame census $fl0 -> $fl1 (the census cannot see a server-sent particle)"
echo "  particles setting: $(ctl options-get particles)"
stand_behind "$X0" $S_Z
ctl wait 20 >/dev/null
s1=$(suction "$s_n")
m1=$(made)
emitted0=$(emitted_of "$s0"); emitted1=$(emitted_of "$s1")
seen0=$(seen_of "$s0"); seen1=$(seen_of "$s1")
[ -n "$emitted0" ] && [ -n "$emitted1" ] && [ -n "$seen0" ] && [ -n "$seen1" ] \
    || fail "the suction readout did not answer ('$s0' -> '$s1')"
echo "  readout: $s1"
echo "  occupied mouth: emitted $emitted0 -> $emitted1, seen $seen0 -> $seen1, census smoke $m0 -> $m1"
python3 -c "import sys; sys.exit(0 if $emitted1 - $emitted0 > 0 else 1)" \
    || fail "the mouth with a traveller in it emitted no suction particles ($emitted0 -> $emitted1)"
python3 -c "import sys; sys.exit(0 if $seen1 - $seen0 > 0 else 1)" \
    || fail "the client never created the emitted suction particles ($seen0 -> $seen1; is the carried sprite set loaded?)"
python3 -c "import sys; sys.exit(0 if $m1 - $m0 > 0 else 1)" \
    || fail "the particle census did not count the client's suction particles ($m0 -> $m1)"
# One frame of the occupied mouth, aimed at the entrance while it still emits.
ctl look-at-block $X0 $Y $S_Z up >/dev/null
ctl wait 2 >/dev/null
SHOT_DIR=${SHOT_DIR:-$SCRATCH/shots}
mkdir -p "$SHOT_DIR"
SHOT="$SHOT_DIR/create_hypertube-suction.png"
ctl screenshot "$SHOT" >/dev/null
[ -s "$SHOT" ] || fail "the suction screenshot was not written"
echo "  frame: $SHOT ($(stat -c %s "$SHOT") bytes)"
# Empty-mouth control: the traveller is far from the mouth. The baseline is
# s1's own counter: anchored on s0's, c0 could return s1's line again and the
# window would include emissions from before the teleport (measured run
# 50539735764: 8, all of them before the tp settled).
end_cmd "tp @s $((X0 + 10)).5 $Y $((S_Z + 20)).5"
ctl wait 25 >/dev/null
c0=$(suction "$(n_of "$s1")"); c_n=$(n_of "$c0")
cm0=$(made)
ctl wait 20 >/dev/null
c1=$(suction "$c_n")
cm1=$(made)
cemitted0=$(emitted_of "$c0"); cemitted1=$(emitted_of "$c1")
cseen0=$(seen_of "$c0"); cseen1=$(seen_of "$c1")
echo "  empty mouth: emitted $cemitted0 -> $cemitted1, seen $cseen0 -> $cseen1, census smoke $cm0 -> $cm1"
EMPTY_DELTA=0
if [ "$SELFTEST" = 4 ]; then
    selftest_note "the empty mouth to make particles"
    EMPTY_DELTA=1
fi
python3 -c "import sys; sys.exit(0 if $cemitted1 - $cemitted0 == $EMPTY_DELTA else 1)" \
    || fail "the empty mouth emitted $((cemitted1 - cemitted0)) suction particles, expected $EMPTY_DELTA"
python3 -c "import sys; sys.exit(0 if $cseen1 - $cseen0 == 0 else 1)" \
    || fail "the client created $((cseen1 - cseen0)) suction particles with the mouth empty"
python3 -c "import sys; sys.exit(0 if $cm1 - $cm0 == $EMPTY_DELTA else 1)" \
    || fail "the empty mouth's client made $((cm1 - cm0)) smoke particles, expected $EMPTY_DELTA"
echo "  the occupied mouth made particles and the empty one made none"

echo "== O: a run with a corner follows the turn to the far entrance =="
# An L: near entrance facing east at (X0, 0), tubes X0+1..X0+6 on z=0, the corner
# tube at CX=X0+7 z=0, tubes CX z=1..6, far entrance facing north at CX z=7.
# The corner's state names only north_south (the jar's precedence: the south
# tube outranks the west one), so the walk must turn onto the new axis.
CX=$((X0 + 7))
L_FAR_Z=7
L_EXIT_X=$(python3 -c "print($CX + 0.5)")
L_EXIT_Z=$(python3 -c "print($L_FAR_Z + 0.5 + 1.5)")
build_l() {
    end_cmd "setblock $CX $Y $L_FAR_Z ${ENTRANCE_NORTH}"
    end_cmd "fill $CX $Y 1 $CX $Y 6 ${TUBE_NS}"
    end_cmd "setblock $CX $Y 0 ${TUBE_NS}"
    end_cmd "fill $((X0 + 1)) $Y 0 $((CX - 1)) $Y 0 ${TUBE_EW}"
    end_cmd "setblock $X0 $Y 0 ${ENTRANCE_EAST}"
    ctl wait 4 >/dev/null
}
build_l
[ "$(block_state $CX $Y 0)" = "$TUBE_NS" ] \
    || fail "the corner tube reads '$(block_state $CX $Y 0)', expected $TUBE_NS"
[ "$(block_state $((CX - 1)) $Y 0)" = "$TUBE_EW" ] \
    || fail "the tube before the corner reads '$(block_state $((CX - 1)) $Y 0)', expected the east/west arm"
stand_behind "$X0" 0
read -r ox oy oz oticks < <(wait_moved_and_settle 60)
echo "  after the L ride: x=$ox y=$oy z=$oz ticks=$oticks"
L_EXPECT_Z=$L_EXIT_Z
if [ "$SELFTEST" = 1 ]; then
    selftest_note "the traveller at z=0.5 instead of $L_EXIT_Z"
    L_EXPECT_Z=0.5
fi
python3 -c "import sys; sys.exit(0 if abs($ox - $L_EXIT_X) <= 0.15 else 1)" \
    || fail "the L run left the traveller at x=$ox, expected $L_EXIT_X"
python3 -c "import sys; sys.exit(0 if abs($oz - $L_EXPECT_Z) <= 0.15 else 1)" \
    || fail "the L run left the traveller at z=$oz, expected $L_EXPECT_Z (the far entrance's centre + 1.5)"
echo "  the run turned at the corner and arrived at x=$ox z=$oz"
ctl wait 45 >/dev/null # the 40-tick re-entry guard of the ride above, then the guard expires

echo "== P: control — with the corner removed the run ends at the corner =="
end_cmd "setblock $CX $Y 0 minecraft:air"
stand_behind "$X0" 0
read -r px py pz pticks < <(wait_moved_and_settle 60)
echo "  after the straight ride: x=$px y=$py z=$pz ticks=$pticks"
python3 -c "import sys; sys.exit(0 if abs($px - $CX) <= 0.15 else 1)" \
    || fail "the run without the corner left the traveller at x=$px, expected the corner's face x=$CX.0"
python3 -c "import sys; sys.exit(0 if abs($pz - 0.5) <= 0.15 else 1)" \
    || fail "the run without the corner reached z=$pz: the far entrance at z=$((L_FAR_Z + 0.5)) must never be reached"
echo "  the run stopped at the corner and never reached the far entrance"
ctl wait 45 >/dev/null # the control ride's re-entry guard, so leg A is not delayed
# Clear the L: the lanes below use this area.
end_cmd "fill $X0 $Y 0 $CX $Y $L_FAR_Z minecraft:air"
ctl wait 4 >/dev/null

echo "== A/B: a run of $RUN_TUBES tubes between two entrances carries the player =="
build_run 0 "$RUN_TUBES"
echo "  run: entrance $X0, tubes $((X0 + 1))..$((X0 + RUN_TUBES)), entrance $FAR, path $PATH_BLOCKS blocks"
stand_behind "$X0" 0
before=$(sample)
echo "  before: $before"
ctl wait 3 >/dev/null

# The straight part of the path: sample every 2 ticks and keep the points
# between the first tube centre and the far entrance's centre.
SAMPLES=$SCRATCH/samples.tsv
: > "$SAMPLES"
for _ in $(seq 1 10); do
    ctl wait 1 >/dev/null
    read -r x y z ticks < <(sample)
    ticks=${ticks%.*}
    echo "  x=$x y=$y z=$z ticks=$ticks" >&2
    if python3 -c "import sys; sys.exit(0 if $((X0 + 1)) <= $x <= $((FAR)) else 1)"; then
        printf '%s\t%s\n' "$ticks" "$x" >> "$SAMPLES"
    fi
done
[ "$(wc -l < "$SAMPLES")" -ge 2 ] || fail "fewer than two samples landed on the straight part of the run"
MEASURED=$(python3 - "$SAMPLES" <<'PY'
import statistics
import sys
rows = [line.split() for line in open(sys.argv[1]) if line.strip()]
rates = []
for (t0, x0), (t1, x1) in zip(rows, rows[1:]):
    dt = int(t1) - int(t0)
    if dt > 0:
        rates.append((float(x1) - float(x0)) / dt)
print(round(statistics.median(rates), 4) if rates else "")
PY
)
echo "  measured $MEASURED blocks a tick over $(wc -l < "$SAMPLES") samples of the straight run"
python3 -c "import sys; sys.exit(0 if abs($MEASURED - $SPEED) <= 0.03 else 1)" \
    || fail "the ride moved $MEASURED blocks a tick, expected the jar's $SPEED"

# Let the ride finish, then read where it left the player. The ride is 23.6
# blocks at 0.5 a tick (48 ticks) and a few of them are already spent by the
# samples above; a fixed 24-tick wait raced it on a slow runner (run
# 50202017087 read x=221.88 mid-ride), so wait on the condition: x stops changing.
read -r ex ey ez eticks < <(settle 40)
echo "  after: x=$ex y=$ey z=$ez ticks=$eticks"
ARRIVED=$EXIT_X
if [ "$SELFTEST" = 1 ]; then
    selftest_note "the traveller at $((X0 + 5)).0 instead of $ARRIVED"
    ARRIVED=$((X0 + 5))
fi
python3 -c "import sys; sys.exit(0 if abs($ex - $ARRIVED) <= 0.15 else 1)" \
    || fail "the ride left the traveller at x=$ex, expected $ARRIVED (1.5 past the far entrance's centre)"
python3 -c "import sys; sys.exit(0 if abs($ez - 0.5) <= 0.15 else 1)" \
    || fail "the ride left the traveller at z=$ez, expected the run's z 0.5"
echo "  the ride ended at x=$ex (expected $ARRIVED), z=$ez"

echo "== C: control — an entrance whose mouth faces air moves nobody =="
end_cmd "setblock $X0 $Y 4 ${ID}:hypertube_entrance[facing=east,open=false]"
ctl wait 4 >/dev/null
stand_behind "$X0" 4
ctl wait 20 >/dev/null
read -r cx cy cz cticks < <(sample)
echo "  after 20 ticks: x=$cx y=$cy z=$cz"
python3 -c "import sys; sys.exit(0 if abs($cx - ($X0 - 0.5)) <= 0.15 and abs($cz - 4.5) <= 0.15 else 1)" \
    || fail "an entrance facing air moved the traveller to ($cx, $cy, $cz)"
echo "  the player stayed at the mouth's cell"

echo "== D: control — a lone tube with no entrance moves nobody =="
end_cmd "setblock $((X0 + 2)) $Y 8 ${TUBE_EW}"
ctl wait 4 >/dev/null
end_cmd "tp @s $((X0 + 2)).5 $Y 8.5"
ctl wait 20 >/dev/null
read -r dx dy dz dticks < <(sample)
echo "  after 20 ticks: x=$dx y=$dy z=$dz"
python3 -c "import sys; sys.exit(0 if abs($dx - ($X0 + 2.5)) <= 0.15 and abs($dz - 8.5) <= 0.15 else 1)" \
    || fail "a lone tube moved the traveller to ($dx, $dy, $dz)"
echo "  the player stayed in the tube"

echo "== E: a solid wall in the run stops it =="
# Entrance, two tubes, stone, two more tubes, a far entrance: the run ends at
# the tube before the wall, so the traveller never reaches the far entrance.
build_run -4 2 no
end_cmd "setblock $((X0 + 3)) $Y -4 minecraft:stone"
ctl wait 2 >/dev/null
end_cmd "setblock $((X0 + 4)) $Y -4 ${TUBE_EW}"
end_cmd "setblock $((X0 + 5)) $Y -4 ${TUBE_EW}"
end_cmd "setblock $((X0 + 6)) $Y -4 ${ID}:hypertube_entrance[facing=west,open=false]"
ctl wait 4 >/dev/null
stand_behind "$X0" -4
ctl wait 30 >/dev/null
read -r wx wy wz wticks < <(sample)
health=$(ctl state | jq -r '.player.health')
echo "  after 30 ticks: x=$wx y=$wy z=$wz health=$health"
python3 -c "import sys; sys.exit(0 if $wx < $((X0 + 3)) + 0.6 else 1)" \
    || fail "the traveller reached x=$wx past the wall at $((X0 + 3))"
python3 -c "import sys; sys.exit(0 if $wx < $((X0 + 5)) else 1)" \
    || fail "the traveller reached x=$wx, past the far entrance at $((X0 + 6))"
python3 -c "import sys; sys.exit(0 if $health > 0 else 1)" || fail "the traveller died at the wall"
echo "  the run stopped at the wall: x=$wx, the far entrance at $((X0 + 6)) was never reached"

echo "== F: a placed entrance takes the face its placer looks along =="
ctl command "item replace entity @s hotbar.0 with ${ID}:hypertube_entrance 1" >/dev/null
ctl wait 4 >/dev/null
ctl select 1 >/dev/null
ctl wait 2 >/dev/null
end_cmd "tp @s $((X0 + 9)).5 $Y 12.5"
ctl wait 4 >/dev/null
ctl look-at-block $((X0 + 11)) 100 12 up >/dev/null
ctl wait 2 >/dev/null
ctl place $((X0 + 11)) $Y 12 --item ${ID}:hypertube_entrance >/dev/null
ctl wait 6 >/dev/null
placed=$(block_state $((X0 + 11)) "$Y" 12)
echo "  placed: $placed"
[ "$placed" = "$ENTRANCE_EAST" ] \
    || fail "the placed entrance reads '$placed', expected facing=east"

echo "== G: a placed tube takes its axis from the tube beside it =="
end_cmd "setblock $((X0 + 2)) $Y 2 ${ID}:hypertube"
ctl wait 4 >/dev/null
ctl command "item replace entity @s hotbar.0 with ${ID}:hypertube 1" >/dev/null
ctl wait 4 >/dev/null
ctl select 1 >/dev/null
ctl wait 2 >/dev/null
end_cmd "tp @s $((X0 + 2)).5 $Y 4.5"
ctl wait 4 >/dev/null
ctl look-at-block $((X0 + 3)) 100 2 up >/dev/null
ctl wait 2 >/dev/null
ctl place $((X0 + 3)) "$Y" 2 --item ${ID}:hypertube >/dev/null
ctl wait 6 >/dev/null
mine=$(block_state $((X0 + 3)) "$Y" 2)
neighbour=$(block_state $((X0 + 2)) "$Y" 2)
echo "  placed tube: $mine"
echo "  its neighbour: $neighbour"
[ "$mine" = "${TUBE_EW}" ] \
    || fail "the placed tube reads '$mine', expected the east/west arm"
[ "$neighbour" = "${TUBE_EW}" ] \
    || fail "the tube beside it reads '$neighbour', expected its state to be worked out again"

echo "== H: a villager (not a player) rides the same run =="
# The villager is summoned into the mouth cell **before** the entrance exists, so its
# starting position is stable to read; then the run goes up around it and the sweep
# finds it.
end_cmd "summon minecraft:villager $((X0 - 1)).5 $Y 6.5 {NoAI:1b,Silent:1b,Invulnerable:1b,PersistenceRequired:1b}"
ctl wait 4 >/dev/null
h0=$(mob_pos villager 6.5)
[ -n "$h0" ] || fail "the villager is not in its mouth cell (ctl entities found none in lane z=6.5)"
read -r hx0 hy0 hz0 <<< "$h0"
echo "  villager at: $h0"
python3 -c "import sys; sys.exit(0 if abs($hx0 - ($X0 - 0.5)) <= 0.2 and abs($hz0 - 6.5) <= 0.2 else 1)" \
    || fail "the villager stands at ($hx0, $hy0, $hz0), expected the mouth cell's centre ($(python3 -c "print($X0 - 0.5)"), 6.5)"
build_run 6 "$RUN_TUBES"
# The sweep runs every 10 ticks, then the ride takes ~47 ticks at 0.5 a tick.
ctl wait 30 >/dev/null
h1=$(mob_pos villager 6.5)
[ -n "$h1" ] || fail "the villager vanished from lane z=6.5 during the ride"
read -r hx1 hy1 hz1 <<< "$h1"
echo "  after 30 ticks: $h1"
python3 -c "import sys; sys.exit(0 if $hx1 > $X0 + 1.0 else 1)" \
    || fail "the villager was not pulled into the run: x=$hx1, from $hx0"
# Bounded condition wait for the ride to end (x stops changing), not a fixed 50.
h2=""; prev=""
for _ in $(seq 1 20); do
    h2=$(mob_pos villager 6.5)
    [ -n "$h2" ] || break
    hx2=${h2%% *}
    if [ "$hx2" = "$prev" ]; then break; fi
    prev=$hx2
    ctl wait 5 >/dev/null
done
[ -n "$h2" ] || fail "the villager is gone after its ride"
read -r hx2 hy2 hz2 <<< "$h2"
echo "  after the ride: $h2"
VILLAGER_ARRIVED=$EXIT_X
if [ "$SELFTEST" = 1 ] || [ "$SELFTEST" = 2 ]; then
    selftest_note "the villager at $((X0 + 5)).0 instead of $VILLAGER_ARRIVED"
    VILLAGER_ARRIVED=$((X0 + 5))
fi
python3 -c "import sys; sys.exit(0 if abs($hx2 - $VILLAGER_ARRIVED) <= 0.2 else 1)" \
    || fail "the villager ended at x=$hx2, expected $VILLAGER_ARRIVED (1.5 past the far entrance's centre)"
python3 -c "import sys; sys.exit(0 if abs($hz2 - 6.5) <= 0.2 else 1)" \
    || fail "the villager ended at z=$hz2, expected its lane 6.5"
echo "  the villager rode to x=$hx2, the same 1.5 past the far entrance"

echo "== I: control — a dropped item in a mouth is not a traveller =="
build_run -8 "$RUN_TUBES"
end_cmd "summon minecraft:item $((X0 - 1)).5 $Y -7.5 {Item:{id:\"minecraft:stone\",count:1},NoGravity:1b,Age:1}"
ctl wait 4 >/dev/null
i0=$(mob_pos minecraft:item -7.5)
[ -n "$i0" ] || fail "the item is not in the mouth cell (ctl entities found none in lane z=-7.5)"
read -r ix0 iy0 iz0 <<< "$i0"
echo "  item at: $i0"
ctl wait 40 >/dev/null
i1=$(mob_pos minecraft:item -7.5)
[ -n "$i1" ] || fail "the item is gone after 40 ticks (it despawned, so the run proves nothing)"
read -r ix1 iy1 iz1 <<< "$i1"
echo "  after 40 ticks: $i1"
if [ "$NEGATIVE" = 1 ]; then
    echo "(negative: expecting the item to be pulled, which it must not be)"
    python3 -c "import sys; sys.exit(0 if $ix1 > $ix0 + 1.0 else 1)" \
        || fail "negative run: the item stayed put, so the inverted assertion failed as designed (this proves leg I's own assertion can fail)"
else
    python3 -c "import sys; sys.exit(0 if abs($ix1 - $ix0) <= 0.2 and abs($iz1 - $iz0) <= 0.2 else 1)" \
        || fail "a dropped item was pulled into the run: it moved from ($ix0, $iy0, $iz0) to ($ix1, $iy1, $iz1)"
fi
echo "  the item stayed where it was dropped"

echo "== K: the jar's blacklist — a wither in a mouth does not travel =="
build_run 12 "$RUN_TUBES"
end_cmd "summon minecraft:wither $((X0 - 1)).5 $Y 12.5 {NoAI:1b,Silent:1b,Invulnerable:1b,PersistenceRequired:1b}"
ctl wait 4 >/dev/null
k0=$(mob_pos wither 12.5)
[ -n "$k0" ] || fail "the wither is not in its mouth cell (ctl entities found none in lane z=12.5)"
read -r kx0 ky0 kz0 <<< "$k0"
echo "  wither at: $k0"
ctl wait 40 >/dev/null
k1=$(mob_pos wither 12.5)
[ -n "$k1" ] || fail "the wither is gone after 40 ticks, so the run proves nothing"
read -r kx1 ky1 kz1 <<< "$k1"
echo "  after 40 ticks: $k1"
python3 -c "import sys; sys.exit(0 if abs($kx1 - $kx0) <= 0.2 and abs($kz1 - $kz0) <= 0.2 else 1)" \
    || fail "a wither was pulled into the run: it moved from ($kx0, $ky0, $kz0) to ($kx1, $ky1, $kz1)"
echo "  the wither stayed: the default blacklist refused it"

echo "== L: both carried recipes are craftable, and consume their ingredients =="
CRAFT_X=$((X0 + 10))
CRAFT_Z=-12
end_cmd "setblock $CRAFT_X $Y $CRAFT_Z minecraft:crafting_table"
ctl wait 4 >/dev/null
[ "$(block_state "$CRAFT_X" "$Y" "$CRAFT_Z")" = "minecraft:crafting_table" ] \
    || fail "the crafting table did not place at $CRAFT_X,$Y,$CRAFT_Z"
python3 "$PORT/tools/craft_check.py" "$SOCK" "$CTL" "$CRAFT_X" "$Y" "$CRAFT_Z" \
    || fail "the carried recipes did not craft as declared"
ctl close >/dev/null 2>&1 || true
ctl wait 4 >/dev/null
echo "  both recipes crafted (16 tubes, 1 entrance) and their ingredients were consumed"

echo "== M: both blocks drop themselves (the carried loot tables) =="
# The loot tables carry two shapes 26.3's own tables never use (`bonus_rolls`
# and `"rolls": 1.0`); breaking the blocks in survival is what proves the game
# accepts them.
LOOT_Z=-13
LOOT_A=$((X0 + 14))
LOOT_B=$((X0 + 16))
end_cmd "setblock $LOOT_A $Y $LOOT_Z ${ID}:hypertube"
end_cmd "setblock $LOOT_B $Y $LOOT_Z ${ID}:hypertube_entrance[facing=east,open=false]"
ctl wait 4 >/dev/null
TUBE_LONE="${ID}:hypertube[connected=false,east_west=false,north_south=false,up_down=false]"
[ "$(block_state "$LOOT_A" "$Y" "$LOOT_Z")" = "$TUBE_LONE" ] \
    || fail "the loot tube did not place (got '$(block_state "$LOOT_A" "$Y" "$LOOT_Z")')"
ctl command "gamemode survival @s" >/dev/null
ctl command "clear @s" >/dev/null 2>&1 || true
ctl command "item replace entity @s hotbar.0 with minecraft:iron_pickaxe 1" >/dev/null
ctl select 1 >/dev/null
ctl wait 4 >/dev/null
end_cmd "tp @s $(python3 -c "print($LOOT_A + 0.5)") $Y $(python3 -c "print($LOOT_Z + 1.5)")"
ctl wait 6 >/dev/null
ctl break "$LOOT_A" "$Y" "$LOOT_Z" >/dev/null
ctl wait 5 >/dev/null
[ "$(block_state "$LOOT_A" "$Y" "$LOOT_Z")" = "minecraft:air" ] \
    || fail "the loot tube was not broken (it reads '$(block_state "$LOOT_A" "$Y" "$LOOT_Z")')"
# Stand on the broken cell: the drop spawns there and the pickup radius is one block,
# so reading the inventory from 1.5 blocks away raced it (runs 50203580303/50207012077).
end_cmd "tp @s $(python3 -c "print($LOOT_A + 0.5)") $Y $(python3 -c "print($LOOT_Z + 0.5)")"
ctl wait 5 >/dev/null
tubes_held=$(hold create_hypertube:hypertube 1 20)
echo "  broke the tube in survival: inventory holds $tubes_held tube(s)"
[ "$tubes_held" = 1 ] || fail "breaking a tube dropped $tubes_held tube(s), expected 1"
end_cmd "tp @s $(python3 -c "print($LOOT_B + 0.5)") $Y $(python3 -c "print($LOOT_Z + 1.5)")"
ctl wait 6 >/dev/null
ctl break "$LOOT_B" "$Y" "$LOOT_Z" >/dev/null
ctl wait 5 >/dev/null
[ "$(block_state "$LOOT_B" "$Y" "$LOOT_Z")" = "minecraft:air" ] \
    || fail "the loot entrance was not broken (it reads '$(block_state "$LOOT_B" "$Y" "$LOOT_Z")')"
end_cmd "tp @s $(python3 -c "print($LOOT_B + 0.5)") $Y $(python3 -c "print($LOOT_Z + 0.5)")"
ctl wait 5 >/dev/null
entrances_held=$(hold create_hypertube:hypertube_entrance 1 20)
echo "  broke the entrance in survival: inventory holds $entrances_held entrance(s)"
[ "$entrances_held" = 1 ] || fail "breaking an entrance dropped $entrances_held entrance(s), expected 1"
ctl command "gamemode creative @s" >/dev/null
ctl wait 4 >/dev/null
echo "  both loot tables dropped one of their own block"

echo "== J: control — a sneaking traveller is not pulled, standing one is =="
build_run 8 "$RUN_TUBES"
# Sneak **before** stepping into the mouth: the entrance pulls a standing
# traveller on the very next tick, so pressing shift afterwards would already be
# too late to test the refusal.
ctl key shift down >/dev/null
ctl wait 2 >/dev/null
KEYS=$(ctl status 2>/dev/null | jq -c '.keys // []' 2>/dev/null || true)
echo "  keys held: ${KEYS:-unavailable}"
stand_behind "$X0" 8
ctl wait 6 >/dev/null
j0=$(sample)
ctl wait 30 >/dev/null
j1=$(sample)
echo "  sneaking, after 30 ticks: $j1"
read -r jx0 jy0 jz0 _ < <(echo "$j0")
read -r jx1 jy1 jz1 _ < <(echo "$j1")
python3 -c "import sys; sys.exit(0 if abs($jx1 - $jx0) <= 0.2 else 1)" \
    || fail "a sneaking traveller was pulled into the run: x=$jx1, from $jx0"
ctl key shift up >/dev/null
ctl wait 30 >/dev/null
j2=$(sample)
read -r jx2 jy2 jz2 _ < <(echo "$j2")
echo "  standing, after 30 more ticks: $j2"
python3 -c "import sys; sys.exit(0 if $jx2 > $jx0 + 1.0 else 1)" \
    || fail "the same traveller standing was not pulled: x=$jx2, from $jx0 (sneak released)"
echo "  sneak refused the pull, and the same player standing rode"

echo "== N: one rendered frame of the run (read-open against these assertions) =="
SHOT_DIR=${SHOT_DIR:-$SCRATCH/shots}
mkdir -p "$SHOT_DIR"
SHOT="$SHOT_DIR/create_hypertube-run.png"
ctl screenshot "$SHOT" >/dev/null
[ -s "$SHOT" ] || fail "the screenshot was not written"
echo "  frame: $SHOT ($(stat -c %s "$SHOT") bytes)"

echo "== Q: the entity-list config (WHITELIST) decides who rides =="
stop_game
write_config \
    'entityListMode = "WHITELIST"' \
    'entityWhitelist = ["minecraft:villager"]' \
    'entityBlacklist = ["minecraft:wither", "minecraft:ender_dragon"]'
launch
# A known player spot inside the arena: `ctl entities <radius>` is read around it,
# and a relaunch restores wherever the player stood when the game quit.
end_cmd "tp @s $((X0 + 10)).5 $Y -10.5"
ctl wait 4 >/dev/null
summon_traveller villager 14
summon_traveller cow 16
ctl wait 4 >/dev/null
q_v0=$(mob_pos villager 14.5)
q_c0=$(mob_pos cow 16.5)
[ -n "$q_v0" ] || fail "the villager is not in its mouth cell (lane z=14.5)"
[ -n "$q_c0" ] || fail "the cow is not in its mouth cell (lane z=16.5)"
echo "  before: villager $q_v0; cow $q_c0"
build_run 14 "$RUN_TUBES"
build_run 16 "$RUN_TUBES"
ctl wait 30 >/dev/null
q_v1=$(mob_pos villager 14.5)
[ -n "$q_v1" ] || fail "the villager vanished after the pull"
echo "  villager after 30 ticks: $q_v1"
python3 -c "import sys; sys.exit(0 if ${q_v1%% *} > $X0 + 1.0 else 1)" \
    || fail "the whitelisted villager was not pulled: $q_v1, from $q_v0"
ctl wait 15 >/dev/null
q_c1=$(mob_pos cow 16.5)
[ -n "$q_c1" ] || fail "the cow vanished after 45 ticks"
echo "  cow after 45 ticks: $q_c1"
COW_EXPECTED=${q_c0%% *}
if [ "$SELFTEST" = 3 ]; then
    selftest_note "the cow at $((X0 + 5)).0 instead of its mouth"
    COW_EXPECTED=$(python3 -c "print($X0 + 5)")
fi
python3 -c "import sys; sys.exit(0 if abs(${q_c1%% *} - $COW_EXPECTED) <= 0.2 else 1)" \
    || fail "the cow ended at x=${q_c1%% *}, expected $COW_EXPECTED (WHITELIST keeps an unlisted kind at its mouth)"
echo "  the whitelisted villager rode and the unlisted cow stayed"

echo "== R: the traveller_entities tag decides in the tag modes =="
stop_game
# TAG_WITH_BLACKLIST with the villager blacklisted is a three-way read: the cow
# rides only if the carried tag is visible, the villager stays only if this new
# config is in force, and the zombie stays only if the tag gates.
write_config \
    'entityListMode = "TAG_WITH_BLACKLIST"' \
    'entityBlacklist = ["minecraft:villager"]'
launch
end_cmd "tp @s $((X0 + 10)).5 $Y -2.5"
ctl wait 4 >/dev/null
summon_traveller villager -10
summon_traveller cow -14
summon_traveller zombie -16
ctl wait 4 >/dev/null
r_v0=$(mob_pos villager -9.5)
r_c0=$(mob_pos cow -13.5)
r_z0=$(mob_pos zombie -15.5)
[ -n "$r_v0" ] || fail "the villager is not in its mouth cell (lane z=-9.5)"
[ -n "$r_c0" ] || fail "the cow is not in its mouth cell (lane z=-13.5)"
[ -n "$r_z0" ] || fail "the zombie is not in its mouth cell (lane z=-15.5)"
echo "  before: villager $r_v0; cow $r_c0; zombie $r_z0"
build_run -10 "$RUN_TUBES"
build_run -14 "$RUN_TUBES"
build_run -16 "$RUN_TUBES"
ctl wait 30 >/dev/null
r_c1=$(mob_pos cow -13.5)
[ -n "$r_c1" ] || fail "the cow vanished after the pull"
echo "  cow after 30 ticks: $r_c1"
python3 -c "import sys; sys.exit(0 if ${r_c1%% *} > $X0 + 1.0 else 1)" \
    || fail "the tag's cow was not pulled: $r_c1, from $r_c0 (is the tag visible?)"
ctl wait 15 >/dev/null
r_v1=$(mob_pos villager -9.5)
r_z1=$(mob_pos zombie -15.5)
[ -n "$r_v1" ] || fail "the villager vanished after 45 ticks"
[ -n "$r_z1" ] || fail "the zombie vanished after 45 ticks"
echo "  villager after 45 ticks: $r_v1 (blacklisted, must stay)"
echo "  zombie after 45 ticks: $r_z1 (not tagged, must stay)"
python3 -c "import sys; sys.exit(0 if abs(${r_v1%% *} - ${r_v0%% *}) <= 0.2 else 1)" \
    || fail "the blacklisted villager was pulled: $r_v1, from $r_v0 (the new config was not in force)"
python3 -c "import sys; sys.exit(0 if abs(${r_z1%% *} - ${r_z0%% *}) <= 0.2 else 1)" \
    || fail "the untagged zombie was pulled: $r_z1, from $r_z0 (the tag does not gate)"
echo "  the tagged cow rode, while the blacklisted villager and the untagged zombie stayed"

echo "PASS: an entrance pulled the traveller into a straight run of $RUN_TUBES tubes and carried them at the jar's 0.5 blocks a tick to 1.5 blocks past the far entrance, an L run with a corner followed the turn to 1.5 blocks past its far entrance while the same run without the corner stopped at the corner, an entrance facing air and a lone tube moved nobody, a solid wall stopped the run, a placed entrance and tube took the facing and axis their placement gives them; a villager was pulled from the same mouth cell and rode the same run to the same exit, while a dropped item and a wither in a mouth cell stayed put (the jar's LivingEntity rule and its default blacklist) and a player holding sneak was refused until the sneak was released; both carried recipes crafted in a crafting table (16 tubes, 1 entrance) with their ingredients consumed and a wrong pattern crafted nothing; and both blocks broke in survival dropped one of themselves, and under the entity-list config a whitelisted villager was pulled while an unlisted cow stayed at its mouth, while under the tag modes a tagged cow rode and an untagged zombie and a blacklisted villager stayed; and the suction particle census grew while a traveller stood in an entrance's mouth and stayed still with the mouth empty"
