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
#     (`create_hypertube:hypertube_entrance[facing=east,…]`, `open` following
#     its mouth);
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
#  T  suction sound: with a traveller in the mouth the client starts the jar's
#     looping `create_hypertube:suction` sound, `/create_hypertube sounds` counts
#     the plays and names the loop's state, and `ctl state`'s sound census counts
#     it while a null audio sink lets the engine run; with the mouth empty the
#     loop is stopped, the play count does not grow and the census is 0 again.
#
#  AI the kinetic accelerator: a `hypertube_accelerator` in a straight run joins
#     the pin's `horizon:kinetic` network as a consuming cog. Unpowered, the same
#     run rides at 0.5 a tick and the block reads active=false; with a source on
#     the pin's network the block reads active=true, `/create_hypertube speed`
#     reports ride=0.8500 (64 rpm -> travel_speed(64)/2 = 0.35 added to 0.5) and
#     the measured post-accelerator rate is 0.85. SELFTEST=18 inverts the powered
#     rate to 0.5. One frame of the powered accelerator is written to $SHOT_DIR.
#  AJ the stress-impact config keys: `acceleratorStressImpact` (and the entrance's
#     `entranceStressImpact`) feed the two `horizon:kinetic` cog handlers. The
#     same leg AI run is relaunched with `speedMultiplier = 1.0` and
#     `acceleratorStressImpact = 200.0` against the same 64 rpm source (capacity
#     100): 200 > 100, so the pin's `KineticGraph::resolve_at` marks the network
#     over-stressed, the resolved speed is 0 and the accelerator reads
#     active=false; `/create_hypertube speed` reports ride=0.5000 and the
#     measured rate stays 0.5 a tick. The default 4.0 relaunch (leg AI) reports
#     ride=0.8499 and 0.85 a tick. SELFTEST=19 inverts the over-stressed
#     expectation to the accelerated value. One frame of the over-stressed
#     accelerator is written to $SHOT_DIR.
# SELFTEST=14 flips only AC's walker-stops-at-the-entrance assertion.
# SELFTEST=15 flips only AE's must-drift assertion (the traveller must stay).
# SELFTEST=16 flips only AF's must-be-refused drop (it expects the damage).
# SELFTEST=17 flips only AH's while-pulling expectation (it expects the closed state).
# SELFTEST=1 flips B's, H's and O's arrival assertion (they must FAIL), proving the
# scenario can fail; SELFTEST=2 flips only H's, so the traveller leg is the one
# shown able to fail; SELFTEST=3 flips only Q's cow must-stay assertion;
# SELFTEST=4 flips only S's empty-mouth must-stay-silent assertion; SELFTEST=5
# flips only T's empty-mouth must-not-play assertion; SELFTEST=6 flips only U's
# must-return-to-the-player assertion after the ride; SELFTEST=7 flips only V's
# must-stop assertion after the ride; SELFTEST=8 flips only W's must-drift
# assertion (the traveller must stay after the escape); SELFTEST=9 flips only X's
# doubled expectations (the multiplier and
# its rate) back to the 1x values; SELFTEST=10 flips only Y's corner expectation to
# the right-angle point; SELFTEST=11 flips only Z's straight-model control count;
# SELFTEST=12 flips only AA's powered-entrance lock assertion; SELFTEST=13 flips
# only AB's walker-stops-at-the-tube assertion; SELFTEST=19 flips only AJ's
# over-stressed expectation to the accelerated value.
#  AA the entrance's remaining states: has_block_in_front follows a tube in the
#     cell opposite the facing, a redstone edge toggles locked (powered tracks
#     it), water flowing in waterlogs it, and the lock gates the pull (a locked
#     entrance takes a sneaking traveller, an unlocked one a standing one).
#  AB tube collision: a non-riding player walking into a tube stops at its face
#     (the jar's thin solid box is declared), the engine's collision boxes read
#     back equal to the jar's, and the same run ridden carries the traveller
#     through at 0.5 a tick (the ride's collision exclusions empty the tube
#     cells for it, set on both the server and client halves).
#  AC the entrance's own collision: the jar's mouth-direction box reaching 7 px
#     outside its cell is declared, so a walker into the mouth side stops at its
#     face, `/create_hypertube collision` reads the entrance's engine boxes
#     equal to the jar's with the mouth overlap colliding, and the same walk
#     with the entrance removed passes that point (the control). SELFTEST=14
#     inverts the walk assertion. One frame of the entrance is written to
#     $SHOT_DIR.
#  AE exit momentum: the jar's TravelManager.finishTravel ends a travel with
#     `setDeltaMovement(lastDir * max(speed, 1))`, so at this port's 0.5 a tick
#     a rider leaves the far mouth at 1.0 blocks a tick along the last travel
#     direction instead of stopping dead at the teleport's zero motion. The
#     ride is traced a tick at a time; from the first sample at the exit, the
#     next three ticks must carry the traveller at least 1.0 block further
#     (ground friction spends the 1.0 motion over several ticks), and
#     `/create_hypertube speed` names the exit point and the velocity set.
#     SELFTEST=15 inverts the must-drift assertion (the traveller must stay).
#  AF damage immunity: the jar's finishTravel arms `hypertube_immunity` with
#     LAST_TRAVEL_TIME = now + 2000 ms; ModServerEvents.onEntityHurt zeroes the
#     first hit inside that window (and clears the tag), and a hit on a rider is
#     zeroed too. A run built 9 blocks above the arena floor leaves its rider
#     falling from the far mouth: the landing deals no damage, while the same
#     drop with no ride (before it) and after the window hurts. Fall damage
#     needs survival. SELFTEST=16 inverts the must-be-refused drop.
#  AG the travelling break refusal: while the ride is under way a break of a
#     stone beside the run is refused (the stone stays); after the ride the
#     same player breaks the same stone (ModServerEvents.playerBreakBlock).
#  AH the entrance's open state: while a traveller is pulled through its mouth
#     the entrance reads open=true (the jar's HyperEntranceBlockEntity.tick /
#     canOpen, written with level.setBlock(..., 3)), sampled every tick in one
#     ctl process; once the ride leaves the jar's nearby box it reads
#     open=false again, and `/create_hypertube open` counts the port's own
#     opening and closing writes. SELFTEST=17 expects the closed state while
#     the pull runs, which the open mouth fails.
# The inverted messages carry the hosted workflow's marker
# (`(selftest, must fail)` for SELFTEST=1, `(selftest: must fail)` for a family),
# so the workflow accepts the non-zero exit only when the inversion was reached.
# NEGATIVE=1 inverts leg I (it expects the item to move, which it must not),
# proving that assertion can fail too. Leg N writes one rendered frame to
# $SHOT_DIR (uploaded as the e2e-shots artifact, read-open locally, never kept).
#  U  the detached camera: while the local player rides, the frame hook draws
#     the camera from the ride's own path (a point three points back, looking at
#     the traveller), so the pose is on the run's path at the tube height and
#     away from the player, and the frame's real camera is that pose; after the
#     ride it writes nothing and the camera is back on the player. One frame of
#     the detached view is written to $SHOT_DIR.
#  V  the travelling sound: while the same ride is under way the client loops
#     the jar's travelling event (`create_hypertube:traveling`, whose only sound
#     is `wind_tunnel.ogg`), the sound census counts its channel and
#     `/create_hypertube sounds` names it `state=playing`; after the ride the
#     loop stops, the census is 0 and the readout is `state=none`. The census is
#     keyed by the sound EVENT (`sound_engine.rs`: "The identifier is the sound
#     event, not its selected file"), so the brief's `wind_tunnel` selector
#     (the file) can never match; the event is what is read.
#  W  the escape keybind: with no ride under way, holding the registered key
#     (`key.hypertube.tube_escape`, left shift) changes no readout; while a ride
#     is under way the same hold charges the jar's escape and ends the ride -
#     the camera returns to the player - and the escape is the jar's forced
#     finishTravel: it leaves the traveller with the momentum of their look at
#     max(speed, 1), so the trace's three ticks after the escape carry them on
#     (measured upward: the run's carried collision stops it horizontally).
#     SELFTEST=8 inverts that: it expects them to stay.
#  Y  a corner is a bezier curve, not a right angle: the same L as O, ridden
#     while the traveller's position is sampled every tick through one ctl
#     process (`ctl script`). Inside the corner tube the position lies on the
#     corner's cubic bezier (the jar's BezierConnection: control points 0.4 of
#     the chord along each end's travel direction) within 0.1, and is more than
#     0.2 from the right-angle corner point the straight walk goes through.
#     SELFTEST=10 inverts the second half: it expects the right-angle point and
#     fails on the curve.
#  Z  the curved tube renderer: the submit_custom_geometry hook draws the
#     corner's bezier as a tube (the jar's BezierTextureRenderer draws four
#     segments around it), so the corner frame holds pixels of the curve's own
#     colour, `/create_hypertube renderer` reports the submitted vertex count
#     and sampled positions (each within 0.05 of the bezier), and the frame
#     with the corner removed - only the straight tube models - holds none.
#     SELFTEST=11 inverts the control frame's expected count.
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
# An entrance's state as the game prints it, properties in name order (facing,
# has_block_in_front, locked, open, powered, waterlogged). `open` is dynamic now
# (leg AH asserts it), so `entrance_state` renders every property but it, and
# `entrance_read` strips it from a block reply: only the open leg compares it.
entrance_state() { # entrance_state FACING IN_FRONT LOCKED POWERED WATERLOGGED
    echo "${ID}:hypertube_entrance[facing=$1,has_block_in_front=$2,locked=$3,powered=$4,waterlogged=$5]"
}
entrance_read() { block_state "$1" "$2" "$3" | sed -E 's/,open=(true|false)//'; }
open_of() { echo "$1" | tr ',' '\n' | sed -nE 's/^open=(true|false)\]?$/\1/p'; }
# The accelerator's state as the game prints it: properties in name order.
# `active` is dynamic (it follows the kinetic network), so `accelerator_read`
# strips it and `active_of` reads it alone.
accelerator_state() { # accelerator_state FACING ACCELERATE
    echo "${ID}:hypertube_accelerator[accelerate=$2,facing=$1,open=false,powered=false,waterlogged=false]"
}
accelerator_read() { block_state "$1" "$2" "$3" | sed -E 's/,active=(true|false)//'; }
active_of() { echo "$1" | tr ',' '\n' | sed -nE 's/^active=(true|false)\]?$/\1/p'; }
# The runs' entrances: unlocked (the jar's automatic mode), dry, mouth open.
ENTRANCE_EAST=$(entrance_state east false false false false)
ENTRANCE_WEST=$(entrance_state west false false false false)
ENTRANCE_NORTH=$(entrance_state north false false false false)
# An entrance a player placed: the jar's default LOCKED=true (manual mode).
ENTRANCE_EAST_PLACED=$(entrance_state east false true false false)
ACCELERATOR_EAST=$(accelerator_state east true)

# The End arena: floor y=100, blocks at y=101.
X0=200
Y=101
# The jar's speed at the minimum kinetic speed: 0.4333 + 16/240 blocks a tick.
SPEED=0.5
# Run A: entrance, twenty tubes, entrance; 23.6 blocks of path from the mouth,
# 47 ticks at 0.5 a tick — long enough that two samples of the straight part are
# several ticks apart even though one `ctl` round trip is about six.
RUN_TUBES=20
# Leg U's run: longer, because the camera readout is a chat round trip read
# while the ride is still under way, leg V adds two more reads to it and leg W
# holds the escape key for 50 ticks before the ride may end (a 60-tube run is
# ~125 ticks).
U_TUBES=60
FAR=$((X0 + 1 + RUN_TUBES))          # the far entrance's cell
EXIT_X=$(python3 -c "print($FAR + 0.5 + 1.5)")
PATH_BLOCKS=$(python3 -c "print(round(1.118033988749895 + $RUN_TUBES + 1 + 1.5, 3))")
# The exit momentum (the jar's finishTravel) carries a rider past the far mouth
# at 1.0 block a tick, spent over several ticks by friction: airborne drag 0.91
# sums to at most 1/(1-0.91) = 11.1 blocks. Post-ride position windows allow
# that carry; their lower bound is the arrival check.
EXIT_CARRY=12.0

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
# A null ALSA sink: the sound engine runs, so a played sound is countable in
# `ctl state`'s census, while nothing reaches the speakers. HORIZON_NO_AUDIO
# would silence the engine itself (`engine.loaded = false`) and no sound could
# ever start, which would make the sound leg vacuous. If the null device cannot
# be opened the leg still asserts the port's own play counter and says so.
cat > "$SCRATCH/alsa-null.conf" <<'EOF'
pcm.!default { type null }
EOF
export ALSA_CONFIG_PATH=$SCRATCH/alsa-null.conf
export HORIZON_AUDIO=1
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
        2|3|4|5|6|7|8|9|10|11|12|13|14|15|16|17|18|19) echo "(selftest: must fail) expecting $1" ;;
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
    # One loaded block does not mean the whole box is: the fill refused with
    # "That position is not loaded" while the far corners streamed in (run
    # 50628150732). Retry the two fills until the floor reads back.
    local i
    for i in $(seq 1 30); do
        # Wide enough for leg U's 60-tube run: its exit is x = X0 + 1 + 60 + 2 = 263.
        end_cmd "fill $((X0 - 6)) 100 -16 $((X0 + 70)) 100 16 minecraft:stone"
        ctl wait 6 >/dev/null
        end_cmd "fill $((X0 - 6)) 101 -16 $((X0 + 70)) 108 16 minecraft:air"
        ctl wait 6 >/dev/null
        [ "$(block_state "$X0" 100 0)" = "minecraft:stone" ] && break
        ctl wait 10 >/dev/null
    done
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
    end_cmd "setblock $X0 $Y $z ${ENTRANCE_EAST}"
    ctl wait 2 >/dev/null
    if [ "$far" = yes ]; then
        end_cmd "setblock $((X0 + 1 + tubes)) $Y $z ${ENTRANCE_WEST}"
        ctl wait 2 >/dev/null
    fi
    end_cmd "fill $((X0 + 1)) $Y $z $((X0 + tubes)) $Y $z ${TUBE_EW}"
    ctl wait 2 >/dev/null
    [ "$(entrance_read "$X0" "$Y" "$z")" = "$ENTRANCE_EAST" ] \
        || fail "the entrance did not place at $X0,$Y,$z (got '$(block_state "$X0" "$Y" "$z")')"
    if [ "$far" = yes ]; then
        [ "$(entrance_read $((X0 + 1 + tubes)) "$Y" "$z")" = "$ENTRANCE_WEST" ] \
            || fail "the far entrance did not place at $((X0 + 1 + tubes)),$Y,$z (got '$(block_state $((X0 + 1 + tubes)) "$Y" "$z")')"
    fi
    [ "$(block_state $((X0 + 1)) "$Y" "$z")" = "$TUBE_EW" ] \
        || fail "the first tube did not place at $((X0 + 1)),$Y,$z (got '$(block_state $((X0 + 1)) "$Y" "$z")')"
}

# Standing in the cell behind an entrance's mouth, at the mouth's y (`Y` by
# default; an elevated run passes its own height).
stand_behind() { # stand_behind X Z [Y]
    local y=${3:-$Y}
    end_cmd "tp @s $(python3 -c "print($1 - 0.5)") $y $(python3 -c "print($2 + 0.5)")"
    ctl wait 2 >/dev/null
}

pos_of() { echo "$1" | cut -f1; }
z_of() { echo "$1" | cut -f3; }
ticks_of() { local t; t=$(echo "$1" | cut -f4); t=${t%.*}; echo "${t:-0}"; }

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
# stops at the turn while z keeps moving. A repeated position only counts when
# the tick counter advanced between the reads: a stalled server repeats it
# without the ride having ended (run 50625278414 read a mid-ride sample as the
# ride's end), and three stable reads are required.
settle() { # settle MAX_WAITS
    local last="" cur i=0 stable=0
    while [ "$i" -lt "$1" ]; do
        cur=$(sample)
        if [ -n "$last" ] && [ "$(pos_of "$cur")" = "$(pos_of "$last")" ] \
            && [ "$(z_of "$cur")" = "$(z_of "$last")" ] \
            && [ "$(ticks_of "$cur")" -gt "$(ticks_of "$last")" ]; then
            stable=$((stable + 1))
            if [ "$stable" -ge 3 ]; then
                printf '%s\n' "$cur"
                return 0
            fi
        else
            stable=0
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
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ emitted=.*' | head -n1 || true)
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
# The sound census's count of the port's suction event: `ctl status`'s
# `.sounds.events` lists [event, count] pairs for the sounds holding channels
# (the brief said `ctl state`, but the census is in the status reply -
# `game/runtime/control.rs`, the same reply as the particle census).
sound_census() {
    ctl status | jq -er '[.sounds.events[]? | select(.[0] | startswith("create_hypertube:suction")) | .[1]] | add // 0'
}
# The sounds readout, newest answer past LAST_N: the same wait shape as suction().
sounds() { # sounds LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube sounds" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ plays=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the sounds readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
plays_of() { field "$1" plays; }
# The camera readout, newest answer past LAST_N: the same wait shape as suction().
camera() { # camera LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube camera" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ camera=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the camera readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
# The word value of one named field (`available=yes`, `state=playing`).
word() { echo "$1" | tr ' ' '\n' | sed -nE "s/^$2=([a-z]+)$/\1/p"; }
# The numbers of one bracketed field (`at=[1.5,5.5,0.5]` -> `1.5,5.5,0.5`).
point() { echo "$1" | sed -nE "s/.* $2=\[([-0-9.,]+)\].*/\1/p"; }
# The speed readout, newest answer past LAST_N: the same wait shape as suction().
# The readout's counter is per process, so the first read of each launch asks 0.
# It names the config in force, the speed it gives, the last started ride's speed
# and the last finished ride's exit (where it ended and the momentum set there).
speed_readout() { # speed_readout LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube speed" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ multiplier=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the speed readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
# A decimal field of a readout line (`multiplier=2.0000`).
decimal_of() { echo "$1" | tr ' ' '\n' | sed -nE "s/^$2=([0-9.]+)$/\1/p"; }
# The newest speed readout's n this launch answered, so the next leg asks past it.
SPEED_N=0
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

echo "== T: the suction sound loops at an occupied mouth and stops at an empty one =="
# The same one-tube mouth as S, too short to ride: the traveller stays in it.
# `ctl state`'s sound census counts the sounds the engine holds channels for,
# and `/create_hypertube sounds` names the port's own event even when the
# engine cannot start it (a runner with no audio output).
# The baseline is taken while the mouth is empty (S left the traveller away):
# the loop starts once, so a baseline taken after standing in would miss it.
t0=$(sounds 0); t_plays0=$(plays_of "$t0")
stand_behind "$X0" $S_Z
ctl wait 20 >/dev/null
t1=$(sounds "$(n_of "$t0")")
t_plays1=$(plays_of "$t1")
c1=$(sound_census)
t_avail=$(word "$t1" available); t_state=$(word "$t1" state)
echo "  readout: $t1"
echo "  census: $(ctl status | jq -c '.sounds')"
echo "  occupied mouth: plays $t_plays0 -> $t_plays1, suction census $c1"
[ "$t_avail" = yes ] \
    || fail "the carried sounds.json did not load: create_hypertube:suction is not among the client's sound events (available=$t_avail)"
python3 -c "import sys; sys.exit(0 if $t_plays1 - $t_plays0 > 0 else 1)" \
    || fail "the occupied mouth asked for no suction sound ($t_plays0 -> $t_plays1)"
if [ "$t_state" = playing ]; then
    python3 -c "import sys; sys.exit(0 if $c1 > 0 else 1)" \
        || fail "the sound engine holds no create_hypertube:suction channel ($c1)"
else
    echo "  note: the engine did not start the loop (state=$t_state): with no audio output it holds no channels, so the census cannot count it; the port's play counter is the observable (engine.loaded is false without an output device)"
fi
# Empty-mouth control: the traveller is far from the mouth, so the loop stops
# and no new play is asked for.
end_cmd "tp @s $((X0 + 10)).5 $Y $((S_Z + 20)).5"
ctl wait 25 >/dev/null
t2=$(sounds "$(n_of "$t1")")
t_plays2=$(plays_of "$t2")
c2=$(sound_census)
t_state2=$(word "$t2" state)
echo "  empty mouth: plays $t_plays1 -> $t_plays2, suction census $c1 -> $c2, state $t_state2"
EMPTY_PLAYS=0
if [ "$SELFTEST" = 5 ]; then
    selftest_note "the empty mouth to keep the suction sound"
    EMPTY_PLAYS=1
fi
python3 -c "import sys; sys.exit(0 if $t_plays2 - $t_plays1 == $EMPTY_PLAYS else 1)" \
    || fail "the empty mouth's play delta was $((t_plays2 - t_plays1)), expected $EMPTY_PLAYS"
if [ "$t_state" = playing ]; then
    python3 -c "import sys; sys.exit(0 if $c2 == 0 else 1)" \
        || fail "the emptied mouth still holds $c2 suction sound channel(s)"
fi
[ "$t_state2" != playing ] || fail "the loop is still playing with the mouth empty"
echo "  the occupied mouth started the suction loop and the empty one stopped it"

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
o_end=$(speed_readout "$SPEED_N"); SPEED_N=$(n_of "$o_end")
o_at=$(point "$o_end" at)
echo "  readout: $o_end"
L_EXPECT_Z=$L_EXIT_Z
if [ "$SELFTEST" = 1 ]; then
    selftest_note "the traveller at z=0.5 instead of $L_EXIT_Z"
    L_EXPECT_Z=0.5
fi
# The ride's own exit, exactly, from the mod's readout: the far entrance's
# centre + 1.5 along the last direction.
python3 -c "import sys; x, y, z = (float(v) for v in '$o_at'.split(',')); sys.exit(0 if abs(x - $L_EXIT_X) <= 1e-3 and abs(y - ($Y + 0.5)) <= 1e-3 and abs(z - $L_EXPECT_Z) <= 1e-3 else 1)" \
    || fail "the L ride ended at $o_at, expected ($L_EXIT_X, $((Y)).5, $L_EXPECT_Z)"
# The traveller: at that exit, or carried just past it along the last
# direction by the exit momentum (the jar shoots the rider out of the mouth).
python3 -c "import sys; sys.exit(0 if abs($ox - $L_EXIT_X) <= 0.2 and $L_EXIT_Z - 0.2 <= $oz <= $L_EXIT_Z + $EXIT_CARRY else 1)" \
    || fail "the L run left the traveller at x=$ox z=$oz, expected the far exit ($L_EXIT_X, $L_EXIT_Z) or just past it"
echo "  the run turned at the corner and arrived at x=$ox z=$oz"
ctl wait 45 >/dev/null # the 40-tick re-entry guard of the ride above, then the guard expires

echo "== P: control — with the corner removed the run ends at the corner =="
end_cmd "setblock $CX $Y 0 minecraft:air"
ctl wait 2 >/dev/null
echo "  corner after removal: $(block_state $CX $Y 0); entrance: $(block_state $X0 $Y 0)"
# The ride traced a tick at a time from one ctl process (six reads a tick), so
# a stall is visible: the last sample is the settled position the assertion reads.
P_TRACE=$SCRATCH/p-ride.tsv
# The columns one trace line carries: leg P reads x/z, leg W reads the full
# position (its carry is measured on y, the one axis the tube's slab frees).
sample_ride() { # sample_ride PAIRS [COLUMNS]
    local i columns=${2:-'[.player.position[0], .player.position[2], .ticks]'}
    {
        for i in $(seq 1 "$1"); do
            printf 'state\nstate\nstate\nstate\nstate\nstate\nwait 1\n'
        done
    } | "$CTL" --socket "$SOCK" script 2>/dev/null \
        | jq -r "select(.player.position != null) | $columns | @tsv"
}
stand_behind "$X0" 0
sample_ride 40 > "$P_TRACE"
tail -n 8 "$P_TRACE" | sed 's/^/  ride /'
# The arrival sample: the run ends at the corner's face x=CX and the exit
# momentum only carries the traveller further east, so the first sample at CX
# (within 0.15) is the ride's end.
read -r px pz pticks <<< "$(python3 - "$P_TRACE" "$CX" <<'PY'
import sys
cx = float(sys.argv[2])
rows = [line.split() for line in open(sys.argv[1]) if line.strip()]
for x, z, t in rows:
    if float(x) >= cx - 0.15:
        print(x, z, t)
        break
else:
    print(*rows[-1])
PY
)"
py=$Y
echo "  after the straight ride: x=$px y=$py z=$pz ticks=$pticks (last sample: $(tail -n1 "$P_TRACE"))"
python3 -c "import sys; sys.exit(0 if $CX - 0.15 <= $px <= $CX + $EXIT_CARRY else 1)" \
    || fail "the run without the corner left the traveller at x=$px, expected the corner's face x=$CX.0 or the exit momentum's carry past it"
python3 -c "import sys; sys.exit(0 if abs($pz - 0.5) <= 0.15 else 1)" \
    || fail "the run without the corner reached z=$pz: the far entrance at z=$((L_FAR_Z + 0.5)) must never be reached"
echo "  the run stopped at the corner and never reached the far entrance"
ctl wait 45 >/dev/null # the control ride's re-entry guard, so leg A is not delayed

echo "== Y: a corner is a bezier curve, not a right angle =="
# The same L as O, ridden again while the traveller's position is sampled every
# tick: inside the corner tube it must lie on the corner's bezier (0.1) and
# never at the right-angle corner point the straight walk goes through (0.2).
# At 0.5 a tick the corner is crossed in a tick or two, so up to eight rides
# are sampled until one lands inside it.
build_l
Y_SAMPLES=$SCRATCH/corner.tsv
# One ride's samples, "x z ticks": six state reads then one tick, repeated,
# all through one ctl process (`ctl script`), so the reads are not a process
# spawn apart. Six per tick because the corner is only one tick wide at 0.5 a
# tick: a single read a tick missed it in three rides of four (run 50626556876).
sample_corner_run() { # sample_corner_run PAIRS
    local i
    : > "$Y_SAMPLES"
    {
        for i in $(seq 1 "$1"); do
            printf 'state\nstate\nstate\nstate\nstate\nstate\nwait 1\n'
        done
    } | "$CTL" --socket "$SOCK" script 2>/dev/null \
        | jq -r 'select(.player.position != null) | [.player.position[0], .player.position[2], .ticks] | @tsv' \
            >> "$Y_SAMPLES"
}
# The verdict over the samples: 0 on the expected path, 1 when no sample landed
# in the corner (ride again), 2 when a sample is off the bezier, 3 in the
# SELFTEST inversion when no sample is at the right-angle point.
corner_verdict() { # corner_verdict default|right-angle
    python3 - "$Y_SAMPLES" "$CX" "$1" <<'PY'
import math
import sys

samples, cx_arg, mode = sys.argv[1], float(sys.argv[2]), sys.argv[3]
cx = cx_arg + 0.5                    # the corner tube's centre x
corner = (cx, 0.5)                   # where the right-angle path turns
# The run: A=(cx-1, 0.5) -> N=(cx, 1.5), travelled east then south. The
# runtime's curve is the jar's cubic, sampled max(3, distance) times: the
# control points are 0.4 of the chord along each end's travel direction, and
# the path is the polyline of the sampled points (the ends included).
p0, p3 = (cx - 1.0, 0.5), (cx, 1.5)
chord = math.dist(p0, p3)
control = 0.4 * chord
p1, p2 = (p0[0] + control, p0[1]), (p3[0], p3[1] - control)

def bezier(t):
    u = 1.0 - t
    weights = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
    return (sum(w * p[0] for w, p in zip(weights, (p0, p1, p2, p3))),
            sum(w * p[1] for w, p in zip(weights, (p0, p1, p2, p3))))

detail = max(3, int(chord))
poly = [p0] + [bezier(i / detail) for i in range(1, detail)] + [p3]

def seg_dist(point, a, b):
    (px, pz), (ax, az), (bx, bz) = point, a, b
    dx, dz = bx - ax, bz - az
    length = dx * dx + dz * dz
    t = 0.0 if length == 0 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / length))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))

inside = []
for line in open(samples):
    x, z = (float(v) for v in line.split()[:2])
    if cx - 0.5 <= x <= cx + 0.5 and 0.0 <= z <= 1.0:
        inside.append((x, z))
print(f"  corner samples: {len(inside)}")
worst, nearest = 0.0, math.inf
for x, z in inside:
    to_bezier = min(seg_dist((x, z), poly[i], poly[i + 1]) for i in range(len(poly) - 1))
    to_corner = math.hypot(x - corner[0], z - corner[1])
    worst, nearest = max(worst, to_bezier), min(nearest, to_corner)
    print(f"    x={x:.3f} z={z:.3f} d_bezier={to_bezier:.3f} d_corner={to_corner:.3f}")
if not inside:
    sys.exit(1)
if mode == "right-angle":
    print(f"  nearest to the corner point: {nearest:.3f} (the inversion expects <= 0.2)")
    sys.exit(0 if nearest <= 0.2 else 3)
print(f"  farthest from the bezier: {worst:.3f}; nearest to the corner point: {nearest:.3f}")
sys.exit(0 if worst <= 0.1 and nearest > 0.2 else 2)
PY
}
caught=0
for _ in $(seq 1 8); do
    ctl wait 45 >/dev/null # the previous ride's re-entry guard
    stand_behind "$X0" 0
    sample_corner_run 80
    got=0
    corner_verdict default || got=$?
    case "$got" in
        0) caught=1; break ;;
        1) echo "  no sample landed inside the corner tube; riding again" ;;
        *) fail "a sample is off the corner's bezier (verdict $got)" ;;
    esac
done
[ "$caught" = 1 ] || fail "no ride in eight put a sample inside the corner tube"
if [ "$SELFTEST" = 10 ]; then
    # The inversion expects the straight walk's corner point: on the bezier it
    # must fail, which is what proves the corner assertion can fail.
    selftest_note "the traveller at the right-angle corner point"
    v=0
    corner_verdict right-angle || v=$?
    [ "$v" = 0 ] || fail "the traveller is not at the right-angle corner point (verdict $v)"
fi
# Aim at the corner from beside the run and keep one frame of it.
end_cmd "tp @s $((X0 + 4)).5 $Y 2.5"
ctl wait 4 >/dev/null # the tp lands on the next server tick, before the aim is read
ctl look-at-block $CX $Y 0 up >/dev/null
ctl wait 2 >/dev/null
ctl screenshot "$SHOT_DIR/create_hypertube-corner.png" >/dev/null
[ -s "$SHOT_DIR/create_hypertube-corner.png" ] || fail "the corner screenshot was not written"
ctl wait 45 >/dev/null # this ride's re-entry guard, so leg A is not delayed
# Clear the L: the lanes below use this area.
end_cmd "fill $X0 $Y 0 $CX $Y $L_FAR_Z minecraft:air"
ctl wait 4 >/dev/null

echo "== Z: the curved tube renderer draws the corner's bezier =="
# The gap audit's client row: the jar draws each BezierConnection's tube with
# BezierTextureRenderer, a block-entity renderer. A content block has no block
# entity here, so the client tick finds the corner tubes near the player and the
# submit_custom_geometry hook draws their curves as ARGB quads. The frame's
# count of the curve's own colour is the parsed pixel evidence (the straight
# tube models are textured copper/glass and never that colour), and
# `/create_hypertube renderer` names the submitted vertex count and samples.
build_l
end_cmd "tp @s $(python3 -c "print($CX + 0.5)") $Y -3.5"
ctl wait 6 >/dev/null
ctl look-at-block $CX $Y 0 north >/dev/null
ctl wait 10 >/dev/null
echo "  corner view from: $(sample)"
SHOT_DIR=${SHOT_DIR:-$SCRATCH/shots}
mkdir -p "$SHOT_DIR"
REGION=0.375,0.375,0.625,0.625
RENDER_SHOT="$SHOT_DIR/create_hypertube-renderer.png"
ctl screenshot "$RENDER_SHOT" >/dev/null
[ -s "$RENDER_SHOT" ] || fail "the renderer screenshot was not written"
drawn=$(python3 "$PORT/tools/pixel_count.py" "$RENDER_SHOT" 255 0 255 --tol 8 --region "$REGION")
drawn_all=$(python3 "$PORT/tools/pixel_count.py" "$RENDER_SHOT" 255 0 255 --tol 8)
echo "  corner frame: $drawn curve pixel(s) in the corner cell region ($REGION), $drawn_all in the frame"
renderer() { # renderer LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube renderer" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ corners=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the renderer readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
z1=$(renderer 0)
z_corners=$(field "$z1" corners)
z_vertices=$(field "$z1" vertices)
echo "  readout: $z1"
python3 -c "import sys; sys.exit(0 if $z_corners >= 1 else 1)" \
    || fail "the renderer submitted no corner geometry (corners=$z_corners)"
python3 -c "import sys; sys.exit(0 if $z_vertices > 0 else 1)" \
    || fail "the renderer submitted no vertices (vertices=$z_vertices)"
python3 -c "import sys; sys.exit(0 if $drawn > 0 else 1)" \
    || fail "the corner frame drew no curve pixels ($drawn)"
# Every sampled position lies on the corner's cubic bezier (the jar's
# BezierConnection: control points 0.4 of the chord along each end's travel
# direction, sampled max(3, distance) times), within 0.05.
python3 - "$CX" "$Y" "$(echo "$z1" | sed -n 's/.* at=//p')" <<'PY'
import math
import re
import sys

cx, y = float(sys.argv[1]), float(sys.argv[2])
samples = [
    tuple(float(v) for v in m)
    for m in re.findall(r"\[([-0-9.]+),([-0-9.]+),([-0-9.]+)\]", sys.argv[3])
]
if not samples:
    print("  the readout named no sampled position")
    sys.exit(1)
p0, p3 = (cx - 0.5, y + 0.5, 0.5), (cx + 0.5, y + 0.5, 1.5)
control = 0.4 * math.dist(p0, p3)
p1 = (p0[0] + control, p0[1], p0[2])
p2 = (p3[0], p3[1], p3[2] - control)


def bezier(t):
    u = 1.0 - t
    weights = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
    return tuple(
        sum(w * p[i] for w, p in zip(weights, (p0, p1, p2, p3))) for i in range(3)
    )


detail = max(3, int(math.dist(p0, p3)))
polyline = [p0] + [bezier(i / detail) for i in range(1, detail)] + [p3]


def segment_distance(point, a, b):
    ab = [b[i] - a[i] for i in range(3)]
    ap = [point[i] - a[i] for i in range(3)]
    length = sum(v * v for v in ab)
    t = 0.0 if length == 0 else max(0.0, min(1.0, sum(ap[i] * ab[i] for i in range(3)) / length))
    return math.dist(point, [a[i] + t * ab[i] for i in range(3)])


worst = max(
    min(segment_distance(p, polyline[i], polyline[i + 1]) for i in range(len(polyline) - 1))
    for p in samples
)
print(f"  {len(samples)} sampled position(s); farthest from the bezier: {worst:.4f}")
sys.exit(0 if worst <= 0.05 else 1)
PY
# The straight-model control: with the corner tube removed only the straight
# tube models draw, and none of the curve's geometry is inside the corner cell.
end_cmd "setblock $CX $Y 0 minecraft:air"
ctl wait 12 >/dev/null
CONTROL_SHOT="$SHOT_DIR/create_hypertube-renderer-control.png"
ctl screenshot "$CONTROL_SHOT" >/dev/null
[ -s "$CONTROL_SHOT" ] || fail "the renderer control screenshot was not written"
straight=$(python3 "$PORT/tools/pixel_count.py" "$CONTROL_SHOT" 255 0 255 --tol 8 --region "$REGION")
echo "  straight-model control frame: $straight curve pixel(s)"
CONTROL_EXPECTED=0
if [ "$SELFTEST" = 11 ]; then
    selftest_note "the straight-model control frame to draw the curve"
    CONTROL_EXPECTED=$drawn
fi
[ "$straight" = "$CONTROL_EXPECTED" ] \
    || fail "the straight-model control frame drew $straight curve pixel(s), expected $CONTROL_EXPECTED"
end_cmd "setblock $CX $Y 0 ${TUBE_NS}"
ctl wait 6 >/dev/null
end_cmd "fill $X0 $Y 0 $CX $Y $L_FAR_Z minecraft:air"
ctl wait 4 >/dev/null
echo "  the corner drew the curve and the straight model alone drew none"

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
b_end=$(speed_readout "$SPEED_N"); SPEED_N=$(n_of "$b_end")
b_at=$(point "$b_end" at)
echo "  readout: $b_end"
ARRIVED=$EXIT_X
if [ "$SELFTEST" = 1 ]; then
    selftest_note "the traveller at $((X0 + 5)).0 instead of $ARRIVED"
    ARRIVED=$((X0 + 5))
fi
# The ride's own exit, exactly, from the mod's readout...
python3 -c "import sys; x, y, z = (float(v) for v in '$b_at'.split(',')); sys.exit(0 if abs(x - $ARRIVED) <= 1e-3 and abs(y - ($Y + 0.5)) <= 1e-3 and abs(z - 0.5) <= 1e-3 else 1)" \
    || fail "the ride ended at $b_at, expected ($ARRIVED, $((Y)).5, 0.5)"
# ... and the traveller: there, or carried just past it by the exit momentum.
python3 -c "import sys; sys.exit(0 if $EXIT_X - 0.2 <= $ex <= $EXIT_X + $EXIT_CARRY and abs($ez - 0.5) <= 0.15 else 1)" \
    || fail "the ride left the traveller at x=$ex z=$ez, expected the far exit ($EXIT_X, 0.5) or just past it"
echo "  the ride ended at x=$ex (the readout says $ARRIVED), z=$ez"

echo "== C: control — an entrance whose mouth faces air moves nobody =="
end_cmd "setblock $X0 $Y 4 ${ENTRANCE_EAST}"
ctl wait 4 >/dev/null
stand_behind "$X0" 4
# Two windows: the first settles any residual push from the ride legs before
# it (measured run 50541729560: 0.48 blocks of drift made the absolute check
# fail), the second is what the entrance itself could move. A real pull is
# 0.5 a tick, 10 blocks over this window.
ctl wait 20 >/dev/null
read -r cx0 cy0 cz0 _ < <(sample)
ctl wait 20 >/dev/null
read -r cx cy cz cticks < <(sample)
echo "  after 20+20 ticks: x=$cx0 -> $cx y=$cy z=$cz0 -> $cz"
python3 -c "import sys; sys.exit(0 if abs($cx0 - ($X0 - 0.5)) <= 0.6 and abs($cz0 - 4.5) <= 0.6 else 1)" \
    || fail "the traveller did not stand at the mouth's cell (($cx0, $cz0))"
python3 -c "import sys; sys.exit(0 if abs($cx - $cx0) <= 0.15 and abs($cz - $cz0) <= 0.15 else 1)" \
    || fail "an entrance facing air moved the traveller to ($cx, $cy, $cz)"
echo "  the player stayed at the mouth's cell"

echo "== D: control — a lone tube with no entrance moves nobody =="
end_cmd "setblock $((X0 + 2)) $Y 8 ${TUBE_EW}"
ctl wait 4 >/dev/null
# Stand beside the tube, not inside it: its collision is the jar's thin solid
# box now, and a body inside it is resolved out (which is not the travel this
# control tests).
end_cmd "tp @s $((X0 + 2)).5 $Y 9.5"
ctl wait 20 >/dev/null
read -r dx dy dz dticks < <(sample)
echo "  after 20 ticks: x=$dx y=$dy z=$dz"
python3 -c "import sys; sys.exit(0 if abs($dx - ($X0 + 2.5)) <= 0.15 and abs($dz - 9.5) <= 0.15 else 1)" \
    || fail "a lone tube moved the traveller to ($dx, $dy, $dz)"
echo "  the player stayed beside the tube"

echo "== E: a solid wall in the run stops it =="
# Entrance, two tubes, stone, two more tubes, a far entrance: the run ends at
# the tube before the wall, so the traveller never reaches the far entrance.
build_run -4 2 no
end_cmd "setblock $((X0 + 3)) $Y -4 minecraft:stone"
ctl wait 2 >/dev/null
end_cmd "setblock $((X0 + 4)) $Y -4 ${TUBE_EW}"
end_cmd "setblock $((X0 + 5)) $Y -4 ${TUBE_EW}"
end_cmd "setblock $((X0 + 6)) $Y -4 ${ENTRANCE_WEST}"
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

# Place an item at a cell through the player's use, aimed at the block below it:
# the aim reaches the server through a rotation packet, so a refused use is
# re-aimed and retried once (measured refusals in runs 50742929718 leg F and
# 50837295531 leg G, both with the target still air).
place_aimed() { # place_aimed X Y Z ITEM
    local x=$1 y=$2 z=$3 item=$4 attempt held
    for attempt in 1 2 3; do
        # A wandering mob in the target cell refuses the placement with the
        # ctl's "blocked by an entity" (run 50968999428, both attempts): clear
        # the arena around the player, never the player itself.
        end_cmd "kill @e[type=!player,distance=..8]" >/dev/null 2>&1 || true
        ctl look-at-block "$x" $((y - 1)) "$z" up >/dev/null
        ctl wait 6 >/dev/null
        if ctl place "$x" "$y" "$z" --item "$item" >/dev/null; then
            ctl wait 6 >/dev/null
            return 0
        fi
        held=$(ctl status 2>/dev/null | jq -c '.held' 2>/dev/null || true)
        echo "  place at $x,$y,$z refused (attempt $attempt, held ${held:-unknown}); re-aiming" >&2
        ctl wait 10 >/dev/null
    done
    return 1
}

echo "== F: a placed entrance takes the face its placer looks along =="
ctl command "item replace entity @s hotbar.0 with ${ID}:hypertube_entrance 1" >/dev/null
ctl wait 4 >/dev/null
ctl select 1 >/dev/null
ctl wait 2 >/dev/null
end_cmd "tp @s $((X0 + 9)).5 $Y 12.5"
ctl wait 4 >/dev/null
place_aimed $((X0 + 11)) $Y 12 ${ID}:hypertube_entrance
placed=$(entrance_read $((X0 + 11)) "$Y" 12)
echo "  placed: $placed"
[ "$placed" = "$ENTRANCE_EAST_PLACED" ] \
    || fail "the placed entrance reads '$placed', expected $ENTRANCE_EAST_PLACED"

echo "== G: a placed tube takes its axis from the tube beside it =="
end_cmd "setblock $((X0 + 2)) $Y 2 ${ID}:hypertube"
ctl wait 4 >/dev/null
ctl command "item replace entity @s hotbar.0 with ${ID}:hypertube 1" >/dev/null
ctl wait 4 >/dev/null
ctl select 1 >/dev/null
ctl wait 2 >/dev/null
end_cmd "tp @s $((X0 + 2)).5 $Y 4.5"
ctl wait 4 >/dev/null
place_aimed $((X0 + 3)) $Y 2 ${ID}:hypertube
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
h_end=$(speed_readout "$SPEED_N"); SPEED_N=$(n_of "$h_end")
h_at=$(point "$h_end" at)
echo "  readout: $h_end"
VILLAGER_ARRIVED=$EXIT_X
if [ "$SELFTEST" = 1 ] || [ "$SELFTEST" = 2 ]; then
    selftest_note "the villager at $((X0 + 5)).0 instead of $VILLAGER_ARRIVED"
    VILLAGER_ARRIVED=$((X0 + 5))
fi
# The villager's ride exit, exactly, from the mod's readout...
python3 -c "import sys; x, y, z = (float(v) for v in '$h_at'.split(',')); sys.exit(0 if abs(x - $VILLAGER_ARRIVED) <= 1e-3 and abs(y - ($Y + 0.5)) <= 1e-3 and abs(z - 6.5) <= 1e-3 else 1)" \
    || fail "the villager's ride ended at $h_at, expected ($VILLAGER_ARRIVED, $((Y)).5, 6.5)"
# ... and the villager: there, or carried just past it by the exit momentum
# (a NoAI mob may not move on velocity at all, so both are accepted).
python3 -c "import sys; sys.exit(0 if $EXIT_X - 0.2 <= $hx2 <= $EXIT_X + $EXIT_CARRY and abs($hz2 - 6.5) <= 0.2 else 1)" \
    || fail "the villager ended at x=$hx2 z=$hz2, expected its far exit ($EXIT_X, 6.5) or just past it"
echo "  the villager rode to x=$hx2, the same 1.5 past the far entrance"

echo "== I: control — a dropped item in a mouth is not a traveller =="
build_run -8 "$RUN_TUBES"
# The item is dropped at the mouth cell's west part, clear of the entrance's own
# collision (the jar's shape reaches 7 px into the mouth cell): a dropped item in
# the cell is the control, a collision push out of a solid box is not.
end_cmd "summon minecraft:item $((X0 - 1)).2 $Y -7.5 {Item:{id:\"minecraft:stone\",count:1},NoGravity:1b,Age:1}"
ctl wait 4 >/dev/null
i0=$(mob_pos minecraft:item -7.5)
[ -n "$i0" ] || fail "the item is not in the mouth cell (ctl entities found none in lane z=-7.5)"
read -r ix0 iy0 iz0 <<< "$i0"
echo "  item at: $i0"
ctl wait 40 >/dev/null
i1=$(mob_pos minecraft:item -7.5)
[ -n "$i1" ] || fail "the item is gone after 40 ticks (it despawned, so the run proves nothing): $(ctl entities 48 minecraft:item | head -c 600)"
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
LOOT_C=$((X0 + 18))
end_cmd "setblock $LOOT_A $Y $LOOT_Z ${ID}:hypertube"
end_cmd "setblock $LOOT_B $Y $LOOT_Z ${ENTRANCE_EAST}"
end_cmd "setblock $LOOT_C $Y $LOOT_Z ${ACCELERATOR_EAST}"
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
end_cmd "tp @s $(python3 -c "print($LOOT_C + 0.5)") $Y $(python3 -c "print($LOOT_Z + 1.5)")"
ctl wait 6 >/dev/null
ctl break "$LOOT_C" "$Y" "$LOOT_Z" >/dev/null
ctl wait 5 >/dev/null
[ "$(block_state "$LOOT_C" "$Y" "$LOOT_Z")" = "minecraft:air" ] \
    || fail "the loot accelerator was not broken (it reads '$(block_state "$LOOT_C" "$Y" "$LOOT_Z")')"
end_cmd "tp @s $(python3 -c "print($LOOT_C + 0.5)") $Y $(python3 -c "print($LOOT_Z + 0.5)")"
ctl wait 5 >/dev/null
accelerators_held=$(hold create_hypertube:hypertube_accelerator 1 20)
echo "  broke the accelerator in survival: inventory holds $accelerators_held accelerator(s)"
[ "$accelerators_held" = 1 ] || fail "breaking an accelerator dropped $accelerators_held accelerator(s), expected 1"
ctl command "gamemode creative @s" >/dev/null
ctl wait 4 >/dev/null
echo "  all three loot tables dropped one of their own block"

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

echo "== U: the detached camera while riding =="
# The ride's camera: while the local player rides, the frame hook draws the
# camera from the ride's own path (three points back), looking at the
# traveller; after the ride it writes nothing and the vanilla camera returns.
# `ctl camera status` is read as a control, not as the oracle: it reports only
# the ctl's own view-only camera (active/position/yaw/pitch, no action field),
# which a mod's pose never touches.
build_run 10 "$U_TUBES"
# Leg J's ride must be over before U's baseline read, and its 40-tick re-entry
# guard must expire before U's pull: a fixed 45-tick wait is not enough on a
# slow runner (run 50595646196 read the stale pose of J's ride still under way,
# with the traveller at the run's far end).
camera_last=0
u0=$(camera "$camera_last")
for _ in $(seq 1 40); do
    [ "$(word "$u0" camera)" = off ] && break
    camera_last=$(n_of "$u0")
    ctl wait 5 >/dev/null
    u0=$(camera "$camera_last")
done
echo "  before the ride: $u0"
[ "$(word "$u0" camera)" = off ] || fail "the camera is posed before any ride ('$u0')"
# W control: with no ride under way, holding the escape key changes no readout
# (`camera()` only answers an n past the one it is given, so the counter grows).
ctl key shift down >/dev/null
ctl wait 20 >/dev/null
w0=$(camera "$(n_of "$u0")")
ctl key shift up >/dev/null
echo "  no ride, escape held 20 ticks: $w0"
[ "$(word "$w0" camera)" = off ] || fail "with no ride the escape key posed the camera ('$w0')"
# The re-entry guard the previous ride left behind: 40 ticks from its end.
ctl wait 45 >/dev/null
# The travelling sound's baseline: no ride, so no travelling loop.
v0=$(sounds "$(n_of "$t2")")
echo "  travelling sound before the ride: $v0"
[ "$(word "$v0" state)" = none ] || fail "the sounds readout names a loop before any ride ('$v0')"
# The escape's momentum is the look's (the jar's forced finishTravel). The
# look is aimed up: the traveller is still inside the run, whose carried thin
# slab stops a horizontal carry dead (measured: three steps of 0.0), while the
# vertical direction is free of it, so the momentum itself can be measured.
read -r wpx wpy wpz _ < <(sample)
ctl look-at $wpx $(python3 -c "print($wpy + 40)") $wpz >/dev/null
# No other entity may ride and overwrite the exit readout W names.
end_cmd "kill @e[type=!player]"
ctl wait 2 >/dev/null
stand_behind "$X0" 10
ux=0
for _ in $(seq 1 40); do
    read -r ux uy uz _ < <(sample)
    if python3 -c "import sys; sys.exit(0 if $ux > $((X0 + 5)) else 1)"; then break; fi
    ctl wait 1 >/dev/null
done
python3 -c "import sys; sys.exit(0 if $ux > $((X0 + 5)) else 1)" \
    || fail "the ride never carried the traveller past x=$((X0 + 5)) (x=$ux)"
ctl screenshot "$SHOT_DIR/create_hypertube-camera.png" >/dev/null
[ -s "$SHOT_DIR/create_hypertube-camera.png" ] || fail "the camera screenshot was not written"
# V: the travelling sound, still mid-ride. The census is keyed by the sound
# EVENT, and the jar's travelling event is `create_hypertube:traveling` (its
# only sound is wind_tunnel.ogg): a `wind_tunnel` selector would name the file.
travel_census() {
    ctl status | jq -er '[.sounds.events[]? | select(.[0] | startswith("create_hypertube:traveling")) | .[1]] | add // 0'
}
v1=$(sounds "$(n_of "$v0")")
vcount1=$(travel_census)
echo "  mid-ride: $v1 (travel census $vcount1)"
[ "$(word "$v1" state)" = playing ] \
    || fail "the travelling sound is not playing during the ride ('$v1')"
python3 -c "import sys; sys.exit(0 if $vcount1 > 0 else 1)" \
    || fail "the travelling sound census is $vcount1 during the ride, expected > 0 (is create_hypertube:traveling loaded?)"
u1=$(camera "$(n_of "$u0")")
echo "  mid-ride: $u1"
[ "$(word "$u1" camera)" = pose ] || fail "the camera did not detach during the ride ('$u1')"
IFS=, read -r ax ay az <<< "$(point "$u1" at)"
IFS=, read -r rx ry rz <<< "$(point "$u1" ride)"
IFS=, read -r px py pz <<< "$(point "$u1" player)"
IFS=, read -r cx cy cz <<< "$(point "$u1" cam)"
echo "  at=($ax,$ay,$az) ride=($rx,$ry,$rz) player=($px,$py,$pz) cam=($cx,$cy,$cz)"
# On the run's path: the anchor is a tube centre (y=101.5, the lane's z+0.5) and
# its x is a half-integer, which the traveller's own x is not.
python3 -c "import sys; sys.exit(0 if abs($ay - ($Y + 0.5)) <= 0.1 and abs($az - 10.5) <= 0.1 else 1)" \
    || fail "the camera anchor ($ax,$ay,$az) is not on the run's path (expected y=101.5 z=10.5)"
python3 -c "import sys; x=$ax; sys.exit(0 if abs(x*2 - round(x*2)) < 1e-6 and round(x*2) % 2 == 1 else 1)" \
    || fail "the camera anchor x=$ax is not a path point (a half-integer)"
python3 -c "import sys; sys.exit(0 if $ax < $px - 1.0 else 1)" \
    || fail "the camera anchor x=$ax is not behind the traveller x=$px"
# The frame's real camera is the pose that was written, not the player's eye:
# a failed write would leave it at the traveller, blocks away.
python3 -c "import sys; sys.exit(0 if abs($cx-$ax) <= 2.0 and abs($cz-$az) <= 2.0 else 1)" \
    || fail "the frame camera ($cx,$cy,$cz) is not the written pose ($ax,$ay,$az)"
[ "$(ctl camera status | jq -r '.active')" = false ] \
    || fail "the ctl camera is active: the port's pose must not come from the ctl's view-only camera"
# W: the escape keybind. The jar charges the hold while the player travels and
# sends its escape packet at full charge; the ride must end, and the escape is
# the jar's forced finishTravel: it leaves the traveller with the momentum of
# their look at max(speed, 1), so the next ticks carry them on.
ctl key shift down >/dev/null
# The trace covers the rest of the ride and the carry after the escape (the
# charge completes after ~25 held ticks), a tick at a time through one ctl
# process, so the carry's per-tick steps are visible.
W_TRACE=$SCRATCH/escape.tsv
sample_ride 50 '[.player.position[0], .player.position[1], .player.position[2], .ticks]' > "$W_TRACE"
ctl key shift up >/dev/null
w1=$(camera "$(n_of "$u1")")
echo "  after the escape hold: $w1"
[ "$(word "$w1" camera)" = off ] \
    || fail "after holding the escape key the camera reads '$(word "$w1" camera)', expected off"
# The escape's own exit, from the readout: the velocity it set and where.
w_end=$(speed_readout "$SPEED_N"); SPEED_N=$(n_of "$w_end")
w_at=$(point "$w_end" at); w_vel=$(point "$w_end" exit); w_ok=$(word "$w_end" ok)
echo "  escape readout: $w_end"
python3 -c "
import sys
vel = [float(v) for v in '$w_vel'.split(',')]
sys.exit(0 if '$w_ok' == 'true' and vel[1] > 0.99 and abs(vel[0]) < 0.05 and abs(vel[2]) < 0.05 else 1)" \
    || fail "the escape readout named exit=$w_vel ok=$w_ok, expected the look's momentum, [~0,1,0] true"
W_MODE=drift
if [ "$SELFTEST" = 8 ]; then
    selftest_note "the traveller to stay after the escape instead of drifting on"
    W_MODE=stay
fi
if ! w_adv=$(python3 - "$W_TRACE" "$w_at" "$W_MODE" <<'PY'
import sys

rows = []
for line in open(sys.argv[1]):
    parts = line.split()
    if len(parts) == 4:
        rows.append((int(float(parts[3])), float(parts[1])))
mode = sys.argv[3]
# The last read of each tick is the position after that tick's move.
per_tick = {}
for tick, y in rows:
    per_tick[tick] = y
ys = [per_tick[tick] for tick in sorted(per_tick)]
# The escape is the first upward step no ride tick makes: the ride holds the
# floor, the carry jumps.
start = next((i for i in range(1, len(ys)) if ys[i] - ys[i - 1] > 0.3), None)
if start is None or start + 2 >= len(ys):
    last = ys[-1] if ys else "none"
    print(f"no carry sample after the escape (last y={last})", file=sys.stderr)
    sys.exit(2)
advance = round(ys[start + 2] - ys[start - 1], 4)
steps = [round(ys[i] - ys[i - 1], 4) for i in (start, start + 1, start + 2)]
print(f"carry from y={ys[start - 1]:.4f}, steps={steps}, 3-tick advance={advance}", file=sys.stderr)
print(advance)
sys.exit(0 if (advance < 0.05 if mode == "stay" else advance >= 1.0) else 1)
PY
); then
    fail "leg W: the three ticks after the escape advanced '$w_adv' block(s), expected >= 1.0 (SELFTEST=8 expects < 0.05)"
fi
echo "  the three ticks after the escape: $w_adv blocks"
w_x=$(echo "$w_at" | cut -d, -f1)
python3 -c "import sys; sys.exit(0 if $w_x < $((X0 + 40)) else 1)" \
    || fail "the ride ended at x=$w_x, at the run's far end, not from the escape"
read -r sx sy sz _ < <(settle 80)
# V after: the ride is over, the loop must be stopped and its channel gone.
ctl wait 10 >/dev/null
v2=$(sounds "$(n_of "$v1")")
vcount2=$(travel_census)
echo "  after the ride: $v2 (travel census $vcount2)"
V_AFTER=none
if [ "$SELFTEST" = 7 ]; then
    selftest_note "the travelling sound to keep playing after the ride"
    V_AFTER=playing
fi
[ "$(word "$v2" state)" = "$V_AFTER" ] \
    || fail "after the ride the sounds readout names '$(word "$v2" state)', expected $V_AFTER"
if [ "$V_AFTER" = none ]; then
    [ "$vcount2" = 0 ] || fail "the travelling sound census is $vcount2 after the ride, expected 0"
fi
u2=$(camera "$(n_of "$u1")")
echo "  after the ride (traveller at $sx,$sy,$sz): $u2"
CAMERA_AFTER=off
if [ "$SELFTEST" = 6 ]; then
    selftest_note "the camera to stay detached after the ride"
    CAMERA_AFTER=pose
fi
[ "$(word "$u2" camera)" = "$CAMERA_AFTER" ] \
    || fail "after the ride the camera reads '$(word "$u2" camera)', expected $CAMERA_AFTER"
if [ "$CAMERA_AFTER" = off ]; then
    IFS=, read -r ax2 ay2 az2 <<< "$(point "$u2" cam)"
    IFS=, read -r px2 py2 pz2 <<< "$(point "$u2" player)"
    python3 -c "import sys; sys.exit(0 if (($ax2-$px2)**2 + ($az2-$pz2)**2) ** 0.5 <= 0.6 and 0 <= $ay2-$py2 <= 3 else 1)" \
        || fail "after the ride the camera is at ($ax2,$ay2,$az2), not back on the player ($px2,$py2,$pz2)"
fi
echo "  the camera rode the run's path during the ride and returned to the player after it"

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

echo "== X: speedMultiplier scales the tube's kinetic speed =="
# The jar's speedMultiplier multiplies the tube's kinetic speed **before** its
# speed curve (`TubeUtils.calculateTravelSpeed`: `tubeSpeed *= SPEED_MULTIPLIER`),
# and this port's stand-in kinetic speed is 16 rpm (no Create network). So 2.0
# reads travel_speed(32) = 0.5667 a tick, not twice the 0.5: the curve's first
# term is already saturated. The same run and the same window at 1.0 and at 2.0
# is the differential; the port's own `/create_hypertube speed` readout says
# which multiplier and speed the travel rule actually holds.
X_Z=-6
stop_game
# The per-tick x step of a ride on the straight part of the run in lane Z: the
# first sample waits until the pull has carried the traveller into the run
# (x > X0 + 1), then one ctl process reads the position six times a tick for
# twenty ticks. The distinct x values are the ride's own positions, so every step
# between them is a whole number of ticks' travel: on a straight run the steps
# are exact multiples of the speed (0.5, 0.9999, 1.4999; 0.5666, 1.1333,
# 1.6999). The smallest step of the main phase is therefore the speed itself,
# with no tick counter in the ratio - the counter drifts against the server's
# position under load and skewed earlier pair medians by up to 20 % (0.5833,
# 0.4375, 0.625 against a real 0.5 in runs 50727260270, 50772869975,
# 50794579733), and a window average counted the ride's partial last ticks.
speed_rate() { # speed_rate Z
    stand_behind "$X0" "$1"
    local i x y z t rate out="$SCRATCH/speed-$1.tsv"
    x=""
    for i in $(seq 1 40); do
        read -r x y z t < <(sample)
        if python3 -c "import sys; sys.exit(0 if $x > $((X0 + 1)) else 1)"; then break; fi
        ctl wait 1 >/dev/null
    done
    python3 -c "import sys; sys.exit(0 if $x > $((X0 + 1)) else 1)" \
        || fail "the pull never carried the traveller into the run in lane $1 (x=$x)"
    # Twenty ticks, not ten: the ride is ~42 ticks from the first moved sample,
    # so a slow runner that detects the pull late still samples the straight
    # part (run 50952500115 read fewer than three steps with ten).
    {
        for i in $(seq 1 20); do
            printf 'state\nstate\nstate\nstate\nstate\nstate\nwait 1\n'
        done
    } | "$CTL" --socket "$SOCK" script 2>/dev/null \
        | jq -r 'select(.player.position != null) | .player.position[0]' > "$out"
    rate=$(python3 - "$out" <<'PY'
import sys

values = []
for line in open(sys.argv[1]):
    x = float(line)
    if not values or x != values[-1]:
        values.append(x)
steps = [round(b - a, 4) for a, b in zip(values, values[1:]) if b > a]
# The ride's last ticks advance by less than the speed: stop at the first
# step below a fifth of a block (the slowest ride measured here is 0.25).
main = []
for step in steps:
    if step < 0.2:
        break
    main.append(step)
if len(main) < 3:
    print(f"  per-tick steps: {steps} (main phase {len(main)})", file=sys.stderr)
    sys.exit(1)
# The smallest step is the speed unless the ride's partial last tick is the
# smallest: a real step is the base unit and most steps are its multiples, a
# partial one is not. The base unit is the candidate the MOST steps are
# near-integer multiples of: after the exit momentum, the ride's decay steps
# enter the main phase above 0.2 and one of them can carry three coincidental
# near-multiples (0.3407 had 1x, 2.01x and 4.99x in run 50940268987, so the
# old first-with-three rule picked it over the real 0.5666). Ties go to the
# larger candidate: a divisor of the base matches exactly the same steps.
best = min(main)
most = 0
for candidate in sorted(set(main)):
    near = sum(1 for s in main if abs(s / candidate - round(s / candidate)) < 0.05)
    if near > most or (near == most and candidate > best):
        best, most = candidate, near
print(f"  per-tick steps: {steps} (main phase {len(main)})", file=sys.stderr)
print(round(best, 4))
PY
) || fail "fewer than three per-tick steps on the straight part of lane $1"
    printf '%s\n' "$rate"
}
RATE_1X=0.5
RATE_2X=$(python3 -c "print(round(0.4333 + 32.0 / 240.0, 4))")
stop_game
write_config 'speedMultiplier = 1.0'
launch
build_run $X_Z "$RUN_TUBES"
RATE_MEASURED_1X=$(speed_rate $X_Z)
x1=$(speed_readout 0)
x1_mult=$(decimal_of "$x1" multiplier)
x1_speed=$(decimal_of "$x1" speed)
x1_ride=$(decimal_of "$x1" ride)
echo "  speedMultiplier = 1.0: $x1"
echo "  speedMultiplier = 1.0: measured $RATE_MEASURED_1X a tick"
python3 -c "import sys; sys.exit(0 if abs($x1_mult - 1.0) <= 1e-4 and abs($x1_speed - 0.5) <= 1e-3 and abs($x1_ride - 0.5) <= 1e-3 else 1)" \
    || fail "at speedMultiplier = 1.0 the mod holds multiplier=$x1_mult speed=$x1_speed ride=$x1_ride, expected 1.0, 0.5 and 0.5"
python3 -c "import sys; sys.exit(0 if abs($RATE_MEASURED_1X - $RATE_1X) <= 0.03 else 1)" \
    || fail "at speedMultiplier = 1.0 the ride moved $RATE_MEASURED_1X blocks a tick, expected $RATE_1X"
stop_game
write_config 'speedMultiplier = 2.0'
launch
build_run $X_Z "$RUN_TUBES"
RATE_MEASURED_2X=$(speed_rate $X_Z)
x2=$(speed_readout 0)
x2_mult=$(decimal_of "$x2" multiplier)
x2_speed=$(decimal_of "$x2" speed)
x2_ride=$(decimal_of "$x2" ride)
echo "  speedMultiplier = 2.0: $x2"
echo "  speedMultiplier = 2.0: measured $RATE_MEASURED_2X a tick"
EXPECT_MULT_2X=2.0
EXPECT_RATE_2X=$RATE_2X
if [ "$SELFTEST" = 9 ]; then
    selftest_note "the doubled ride at multiplier 1.0 and $RATE_1X a tick instead of 2.0 and $RATE_2X"
    EXPECT_MULT_2X=1.0
    EXPECT_RATE_2X=$RATE_1X
fi
python3 -c "import sys; sys.exit(0 if abs($x2_mult - $EXPECT_MULT_2X) <= 1e-4 else 1)" \
    || fail "at speedMultiplier = 2.0 the mod holds multiplier=$x2_mult, expected $EXPECT_MULT_2X"
python3 -c "import sys; sys.exit(0 if abs($x2_speed - $EXPECT_RATE_2X) <= 1e-3 and abs($x2_ride - $EXPECT_RATE_2X) <= 1e-3 else 1)" \
    || fail "at speedMultiplier = 2.0 the travel rule rides at speed=$x2_speed ride=$x2_ride, expected $EXPECT_RATE_2X"
python3 -c "import sys; sys.exit(0 if abs($RATE_MEASURED_2X - $EXPECT_RATE_2X) <= 0.03 else 1)" \
    || fail "at speedMultiplier = 2.0 the ride moved $RATE_MEASURED_2X blocks a tick, expected $EXPECT_RATE_2X (the jar's curve at 32 rpm)"
if [ "$SELFTEST" != 9 ]; then
    # The differential: the same run and window is faster with the multiplier on.
    python3 -c "import sys; sys.exit(0 if $RATE_MEASURED_2X > $RATE_MEASURED_1X + 0.03 else 1)" \
        || fail "the speed multiplier did not speed the ride up: $RATE_MEASURED_1X -> $RATE_MEASURED_2X"
fi
echo "  the multiplier took the ride from $RATE_MEASURED_1X to $RATE_MEASURED_2X a tick"

echo "== AA: the entrance's extra states (front block, lock, waterlogging) =="
# The gap audit's row: the jar's HyperEntranceBlock also declares
# has_block_in_front, locked and waterlogged (and power/powered, of which only
# powered is a boolean). Each is read back from `ctl block`, and each that this
# port can drive is driven: a tube in the mouth cell, a redstone edge, and water
# flowing in. The mouth cell is the cell opposite the entrance's facing.
AA_Z=2
AA_LOCK_X=$((X0 + 10))
AA_WATER_X=$((X0 + 20))
AA_RUN_X=$((X0 + 30))
end_cmd "fill $((X0 - 6)) $Y $AA_Z $((X0 + 60)) $Y $AA_Z minecraft:air"
end_cmd "fill $((X0 - 6)) $((Y + 1)) $AA_Z $((X0 + 60)) $((Y + 3)) $AA_Z minecraft:air"
ctl wait 4 >/dev/null
# has_block_in_front: open with the cell opposite the facing empty ...
end_cmd "setblock $X0 $Y $AA_Z $ENTRANCE_EAST_PLACED"
ctl wait 4 >/dev/null
aa0=$(entrance_read $X0 $Y $AA_Z)
[ "$aa0" = "$ENTRANCE_EAST_PLACED" ] \
    || fail "the fresh entrance reads '$aa0', expected $ENTRANCE_EAST_PLACED"
# ... filled once a tube stands in it ...
end_cmd "setblock $((X0 - 1)) $Y $AA_Z ${TUBE_EW}"
ctl wait 4 >/dev/null
aa1=$(entrance_read $X0 $Y $AA_Z)
AA_FRONT=$(entrance_state east true true false false)
[ "$aa1" = "$AA_FRONT" ] \
    || fail "with a tube in its mouth the entrance reads '$aa1', expected $AA_FRONT"
# ... and open again when the tube is gone.
end_cmd "setblock $((X0 - 1)) $Y $AA_Z minecraft:air"
ctl wait 4 >/dev/null
aa2=$(entrance_read $X0 $Y $AA_Z)
[ "$aa2" = "$ENTRANCE_EAST_PLACED" ] \
    || fail "with the mouth cleared the entrance reads '$aa2', expected $ENTRANCE_EAST_PLACED"
echo "  has_block_in_front: $aa0 -> $aa1 -> $aa2"
# locked: the jar's default true; a redstone edge toggles it (ActionTubeBlock
# flips LOCKED on each edge of POWERED, which the powered state tracks).
end_cmd "setblock $AA_LOCK_X $Y $AA_Z $ENTRANCE_EAST_PLACED"
ctl wait 4 >/dev/null
lock0=$(entrance_read $AA_LOCK_X $Y $AA_Z)
[ "$lock0" = "$ENTRANCE_EAST_PLACED" ] \
    || fail "the lock entrance reads '$lock0', expected $ENTRANCE_EAST_PLACED"
end_cmd "setblock $((AA_LOCK_X + 1)) $Y $AA_Z minecraft:redstone_block"
ctl wait 6 >/dev/null
lock1=$(entrance_read $AA_LOCK_X $Y $AA_Z)
LOCK_EXPECTED=$(entrance_state east false false true false)
if [ "$SELFTEST" = 12 ]; then
    selftest_note "the powered entrance to keep its lock"
    LOCK_EXPECTED=$ENTRANCE_EAST_PLACED
fi
[ "$lock1" = "$LOCK_EXPECTED" ] \
    || fail "with redstone beside it the entrance reads '$lock1', expected $LOCK_EXPECTED"
end_cmd "setblock $((AA_LOCK_X + 1)) $Y $AA_Z minecraft:air"
ctl wait 6 >/dev/null
lock2=$(entrance_read $AA_LOCK_X $Y $AA_Z)
[ "$lock2" = "$ENTRANCE_EAST_PLACED" ] \
    || fail "with the redstone gone the entrance reads '$lock2', expected $ENTRANCE_EAST_PLACED"
echo "  locked: $lock0 -> $lock1 -> $lock2"
# waterlogged: a water bucket poured on the entrance fills it (the carried
# template is mangrove roots, a SimpleWaterloggedBlock, so the pin's fluid code
# takes the water as a state instead of replacing the block). A vanilla slab
# under the same bucket is the control (logged, not asserted).
end_cmd "setblock $AA_WATER_X $Y $AA_Z $ENTRANCE_EAST_PLACED"
end_cmd "setblock $((AA_WATER_X + 2)) $Y $AA_Z minecraft:stone_slab"
end_cmd "tp @s $((AA_WATER_X - 2)).5 $Y $(python3 -c "print($AA_Z + 0.5)")"
ctl wait 6 >/dev/null
ctl command "item replace entity @s hotbar.0 with minecraft:water_bucket 1" >/dev/null
ctl select 1 >/dev/null
ctl wait 2 >/dev/null
ctl interact $AA_WATER_X $Y $AA_Z up >/dev/null
ctl wait 6 >/dev/null
wet=$(entrance_read $AA_WATER_X $Y $AA_Z)
end_cmd "tp @s $((AA_WATER_X + 4)).5 $Y $(python3 -c "print($AA_Z + 0.5)")"
ctl wait 6 >/dev/null
ctl command "item replace entity @s hotbar.0 with minecraft:water_bucket 1" >/dev/null
ctl wait 2 >/dev/null
ctl interact $((AA_WATER_X + 2)) $Y $AA_Z up >/dev/null
ctl wait 6 >/dev/null
slab=$(block_state $((AA_WATER_X + 2)) $Y $AA_Z)
echo "  bucket poured: entrance $wet; control slab $slab"
WET_EXPECTED=$(entrance_state east false true false true)
[ "$wet" = "$WET_EXPECTED" ] \
    || fail "after the bucket the entrance reads '$wet', expected $WET_EXPECTED"
echo "  waterlogged: $wet"
# locked gates the pull: a locked entrance takes only a sneaking traveller;
# unlocked, it takes a standing one (leg J's sneak refusal).
# The mouth cell's centre is inside the entrance's 7 px collision overhang, and
# the engine resolves the body out along the shortest axis - z into the next
# cell when it is exactly centred there (run 50971930273 read z=3.404, and the
# pull's cell test then never saw the traveller). Stand 0.3 further back,
# still in the mouth cell, clear of the overhang.
stand_in_mouth() { # stand_in_mouth ENTRANCE_X Z
    end_cmd "tp @s $(python3 -c "print($1 - 0.8)") $Y $(python3 -c "print($2 + 0.5)")"
    ctl wait 2 >/dev/null
}
end_cmd "setblock $AA_RUN_X $Y $AA_Z $ENTRANCE_EAST_PLACED"
end_cmd "fill $((AA_RUN_X + 1)) $Y $AA_Z $((AA_RUN_X + 20)) $Y $AA_Z ${TUBE_EW}"
ctl wait 4 >/dev/null
stand_in_mouth $AA_RUN_X $AA_Z
# A first window settles the residual motion a teleport keeps (leg C's shape),
# then the measured one: a real pull is 0.5 a tick, ten blocks over 20 ticks.
ctl wait 40 >/dev/null
read -r gx0 gy0 gz0 _ < <(sample)
ctl wait 20 >/dev/null
read -r gx1 gy1 gz1 _ < <(sample)
echo "  locked, standing, after 40+20 ticks: x=$gx0 y=$gy0 z=$gz0 -> x=$gx1"
python3 -c "import sys; sys.exit(0 if abs($gx1 - $gx0) <= 0.5 else 1)" \
    || fail "a locked entrance pulled a standing traveller: x=$gx0 -> $gx1"
# The pull reads the traveller's cell, so the body has to be in the mouth cell:
# the tp lands on its centre, but the entrance's own collision can resolve the
# body out of its 7 px, and a fall moves the feet off the entrance's y (run
# 50946588461 read x=228.8 and was never pulled). Re-teleport once if the cell
# is wrong, then report the whole cell instead of only x.
in_mouth() { # in_mouth X Y Z
    python3 -c "import sys; sys.exit(0 if $((AA_RUN_X - 1)) <= $1 < $AA_RUN_X and abs($2 - $Y) <= 0.5 and abs($3 - ($AA_Z + 0.5)) <= 0.5 else 1)"
}
if ! in_mouth "$gx0" "$gy0" "$gz0"; then
    echo "  the traveller left the mouth cell (x=$gx0 y=$gy0 z=$gz0); teleporting again"
    stand_in_mouth $AA_RUN_X $AA_Z
    ctl wait 20 >/dev/null
    read -r gx0 gy0 gz0 _ < <(sample)
fi
in_mouth "$gx0" "$gy0" "$gz0" \
    || fail "the traveller is not in the mouth cell for the pull: x=$gx0 y=$gy0 z=$gz0 (entrance $AA_RUN_X $Y $AA_Z)"
aa_state=$(block_state $AA_RUN_X $Y $AA_Z)
echo "  the entrance before the pull: $aa_state"
case "$aa_state" in
    *"has_block_in_front=false"*"locked=true"*) ;;
    *) fail "the entrance is not a locked open mouth before the pull: $aa_state" ;;
esac
ctl key shift down >/dev/null
KEYS=$(ctl status 2>/dev/null | jq -c '.keys // []' 2>/dev/null || true)
case "$KEYS" in
    *Shift*|*shift*) ;;
    *)
        ctl key shift down >/dev/null
        ctl wait 2 >/dev/null
        KEYS=$(ctl status 2>/dev/null | jq -c '.keys // []' 2>/dev/null || true)
        ;;
esac
echo "  sneaking with keys held: ${KEYS:-unavailable}"
gx2=0
for _ in $(seq 1 40); do
    read -r gx2 gy2 gz2 _ < <(sample)
    if python3 -c "import sys; sys.exit(0 if $gx2 > $((AA_RUN_X + 1)) else 1)"; then break; fi
    ctl wait 5 >/dev/null
done
echo "  locked, sneaking: x=$gx2 y=$gy2 z=$gz2"
python3 -c "import sys; sys.exit(0 if $gx2 > $((AA_RUN_X + 1)) else 1)" \
    || fail "a sneaking traveller was not pulled into a locked entrance: x=$gx2 y=$gy2 z=$gz2, from $gx0"
ctl key shift up >/dev/null
ctl wait 90 >/dev/null # the ride ends and its 40-tick re-entry guard expires
# Unlocked by redstone, the same standing traveller rides.
end_cmd "setblock $AA_RUN_X $((Y + 1)) $AA_Z minecraft:redstone_block"
ctl wait 6 >/dev/null
unlocked=$(block_state $AA_RUN_X $Y $AA_Z)
case "$unlocked" in
    *"locked=false"*) ;;
    *) fail "the redstone did not unlock the entrance ('$unlocked')" ;;
esac
stand_in_mouth $AA_RUN_X $AA_Z
gx3=0
for _ in $(seq 1 40); do
    read -r gx3 gy3 gz3 _ < <(sample)
    if python3 -c "import sys; sys.exit(0 if $gx3 > $((AA_RUN_X + 1)) else 1)"; then break; fi
    ctl wait 5 >/dev/null
done
echo "  unlocked, standing: x=$gx3"
python3 -c "import sys; sys.exit(0 if $gx3 > $((AA_RUN_X + 1)) else 1)" \
    || fail "an unlocked entrance did not pull a standing traveller: x=$gx3, from $gx0"
end_cmd "setblock $AA_RUN_X $((Y + 1)) $AA_Z minecraft:air"
ctl wait 30 >/dev/null

# The multiplier is 2.0 from leg X's second launch: relaunch at the jar's default
# so the ridden rate below is the plain 0.5 one.
stop_game
write_config 'speedMultiplier = 1.0'
launch
echo "== AB: a tube is solid for a walker and empty for a rider =="
# The gap audit's row: the jar gives a tube a thin solid box and empties it only
# for an entity carrying its travel tag. A content block's collision cannot see
# the entity, so the port declares the jar's box and empties it for a riding
# player with the pin's collision exclusions. The same run is walked into (the
# player must stop at the tube's face) and then ridden (the exclusions let the
# traveller through), and `/create_hypertube collision` names the engine's own
# resolved boxes against the jar's numbers.
AB_Z=5
AB_T0=$((X0 + 1))
AB_FACE=$(python3 -c "print($AB_T0 + 0.3125)")
# A three-wide band is cleared first: an adjacent run (leg H's, at z=6) joins
# this lane's tubes on their north/south faces, and the jar's precedence then
# makes them north/south tubes - the run would turn instead of running east.
end_cmd "fill $((X0 - 6)) $Y $((AB_Z - 1)) $((X0 + 12)) $((Y + 3)) $((AB_Z + 1)) minecraft:air"
ctl wait 4 >/dev/null
end_cmd "fill $AB_T0 $Y $AB_Z $((X0 + 10)) $Y $AB_Z ${TUBE_EW}"
ctl wait 4 >/dev/null
end_cmd "tp @s $((X0 - 1)).5 $Y $(python3 -c "print($AB_Z + 0.5)")"
ctl wait 4 >/dev/null
ctl look -90 0 >/dev/null # face east, along the run
ctl wait 2 >/dev/null
ctl move forward 2 >/dev/null
ctl wait 6 >/dev/null
read -r abx aby abz abt < <(sample)
echo "  walked into the tube: x=$abx (the tube's west face is $AB_FACE)"
if [ "$SELFTEST" = 13 ]; then
    selftest_note "the walker past the tube"
    python3 -c "import sys; sys.exit(0 if $abx > $AB_T0 + 1.0 else 1)" \
        || fail "the inverted walk assertion failed as designed: x=$abx stayed under the tube's face (this proves the tube rule can fail)"
else
    python3 -c "import sys; sys.exit(0 if $abx > $X0 + 0.4 and $abx < $AB_T0 + 0.42 else 1)" \
        || fail "the walker was not stopped by the tube: x=$abx, expected between $X0 + 0.4 and its west face $AB_FACE"
fi
# The collision readout, newest answer past LAST_N: the same wait shape as suction().
collision_readout() { # collision_readout LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube collision" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ cell=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the collision readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
ab0=$(collision_readout 0)
echo "  collision readout: $ab0"
AB_BOXES=$(echo "$ab0" | sed -nE 's/.* boxes=(\[\[[^]]*\]\]).*/\1/p')
AB_EXPECTED=$(echo "$ab0" | sed -nE 's/.* expected=(\[\[[^]]*\]\]).*/\1/p')
AB_HAS=$(word "$ab0" has)
[ -n "$AB_BOXES" ] && [ -n "$AB_EXPECTED" ] || fail "the collision readout named no box ('$ab0')"
[ "$AB_BOXES" = "$AB_EXPECTED" ] \
    || fail "the engine's tube collision $AB_BOXES is not the jar's $AB_EXPECTED"
[ "$AB_HAS" = true ] || fail "a full cell box inside the tube reports no collision"
echo "  the engine's tube collision is the jar's: $AB_BOXES"
# The same run ridden: the entrance behind the walker pulls it in, and the ride's
# collision exclusions empty the tube cells it crosses on both halves.
end_cmd "setblock $X0 $Y $AB_Z ${ENTRANCE_EAST}"
ctl wait 4 >/dev/null
AB_RATE=$(speed_rate $AB_Z)
echo "  ridden: $AB_RATE blocks a tick (0.5 is one tube per two ticks)"
python3 -c "import sys; sys.exit(0 if abs($AB_RATE - 0.5) <= 0.03 else 1)" \
    || fail "the rider moved $AB_RATE blocks a tick through the tubes, expected 0.5"
ab1=$(collision_readout "$(n_of "$ab0")")
echo "  collision readout after the ride: $ab1"
read -r ab_srv ab_cli <<< "$(echo "$ab1" | sed -nE 's/.* sets=([0-9]+)\/([0-9]+).*/\1 \2/p')"
python3 -c "import sys; sys.exit(0 if ${ab_srv:-0} > 0 and ${ab_cli:-0} > 0 else 1)" \
    || fail "the ride set no collision exclusions (server ${ab_srv:-0}, client ${ab_cli:-0})"
echo "  both halves set the exclusions ($ab_srv server, $ab_cli client)"

echo "== AC: the entrance's own collision reaches toward its mouth =="
# The gap audit's row: the jar's HyperEntranceBlock.getShape is a mouth-direction
# box reaching 7 px outside its cell (the mouth side is opposite FACING, where
# the traveller stands). The entrance's collision table carries it, so a walker
# approaching the mouth is stopped at its face while the same walk with the
# entrance removed passes that point, and `/create_hypertube collision` reads
# the engine's own resolved boxes against the jar's numbers.
AC_Z=3
AC_X=$X0
AC_FACE=$(python3 -c "print($AC_X - 0.4375)")
AC_STOP=$(python3 -c "print($AC_X - 0.7375)")
end_cmd "fill $((X0 - 8)) $Y $((AC_Z - 1)) $((X0 + 4)) $((Y + 3)) $((AC_Z + 1)) minecraft:air"
ctl wait 4 >/dev/null
end_cmd "setblock $AC_X $Y $AC_Z ${ENTRANCE_EAST}"
ctl wait 4 >/dev/null
[ "$(entrance_read "$AC_X" "$Y" "$AC_Z")" = "$ENTRANCE_EAST" ] \
    || fail "the entrance did not place at $AC_X,$Y,$AC_Z (got '$(block_state "$AC_X" "$Y" "$AC_Z")')"
# The same walk twice: once into the entrance, once after it is removed.
ac_walk() {
    end_cmd "tp @s $(python3 -c "print($AC_X - 2.5)") $Y $(python3 -c "print($AC_Z + 0.5)")"
    ctl wait 4 >/dev/null
    ctl look -90 0 >/dev/null # face east, into the mouth side
    ctl wait 2 >/dev/null
    ctl move forward 1 >/dev/null
    ctl wait 6 >/dev/null
    sample
}
read -r acx _ < <(ac_walk)
echo "  walked into the entrance: x=$acx (the jar's west face is $AC_FACE, expected stop $AC_STOP)"
if [ "$SELFTEST" = 14 ]; then
    selftest_note "the walker past the entrance"
    python3 -c "import sys; sys.exit(0 if $acx > $AC_X - 0.3 else 1)" \
        || fail "the inverted walk assertion failed as designed: x=$acx stayed under the entrance's face (this proves the entrance rule can fail)"
else
    python3 -c "import sys; sys.exit(0 if $AC_X - 0.85 < $acx < $AC_X - 0.62 else 1)" \
        || fail "the walker was not stopped by the entrance: x=$acx, expected near $AC_STOP (its face $AC_FACE minus the player's half width)"
fi
# One frame of the walker against the entrance, aimed at it.
ctl look-at-block $AC_X $Y $AC_Z up >/dev/null
ctl wait 2 >/dev/null
SHOT_DIR=${SHOT_DIR:-$SCRATCH/shots}
mkdir -p "$SHOT_DIR"
AC_SHOT="$SHOT_DIR/create_hypertube-entrance.png"
ctl screenshot "$AC_SHOT" >/dev/null
[ -s "$AC_SHOT" ] || fail "the entrance screenshot was not written"
ac0=$(collision_readout 0)
echo "  collision readout: $ac0"
AC_BOXES=$(echo "$ac0" | sed -nE 's/.* boxes=(\[\[[^]]*\]\]).*/\1/p')
AC_EXPECTED=$(echo "$ac0" | sed -nE 's/.* expected=(\[\[[^]]*\]\]).*/\1/p')
AC_HAS=$(word "$ac0" has)
AC_FACING=$(word "$ac0" facing)
AC_BLOCK=$(word "$ac0" block)
[ -n "$AC_BOXES" ] && [ -n "$AC_EXPECTED" ] || fail "the collision readout named no entrance box ('$ac0')"
[ "$AC_BLOCK" = entrance ] || fail "the collision readout did not name the entrance (block=$AC_BLOCK)"
[ "$AC_FACING" = east ] || fail "the collision readout read facing=$AC_FACING, expected east"
AC_BOXES="$AC_BOXES" AC_EXPECTED="$AC_EXPECTED" python3 -c '
import json, os, sys
jar = [[-0.4375, 0.0, 0.0, 1.0, 1.0, 1.0]]
got = json.loads(os.environ["AC_BOXES"])
exp = json.loads(os.environ["AC_EXPECTED"])
sys.exit(0 if got == jar and exp == jar else 1)
' || fail "the engine's entrance collision $AC_BOXES (jar $AC_EXPECTED) is not the jar's [[-0.4375,0,0,1,1,1]]"
[ "$AC_HAS" = true ] || fail "the mouth-side 7 px overlap reports no collision"
echo "  the engine's entrance collision is the jar's: $AC_BOXES (has=$AC_HAS)"
# The control: the same walk with the entrance removed passes the face.
end_cmd "setblock $AC_X $Y $AC_Z minecraft:air"
ctl wait 4 >/dev/null
read -r acx2 _ < <(ac_walk)
echo "  control walk with the entrance removed: x=$acx2"
python3 -c "import sys; sys.exit(0 if $acx2 > $AC_X - 0.3 else 1)" \
    || fail "the control walker did not pass the entrance's face: x=$acx2, expected past $((AC_X - 0.3))"

echo "== AE: a finished ride leaves the traveller with the jar's exit momentum =="
# The jar's TravelManager.finishTravel ends a travel with
# `setDeltaMovement(lastDir * max(speed, 1))`: at this port's 0.5 a tick that
# is 1.0 along the last travel direction, so a rider is shot out of the far
# mouth instead of stopping dead at the teleport's zero motion. The ride is
# traced a tick at a time; the first sample at the exit anchors the read, and
# the next three ticks must carry the traveller at least 1.0 block further
# (ground friction spends the 1.0 motion over several ticks). SELFTEST=15
# inverts it: it expects the traveller to stay at the mouth.
AE_Z=-12
AE_TUBES=8
AE_FAR=$((X0 + 1 + AE_TUBES))
AE_EXIT_X=$(python3 -c "print($AE_FAR + 0.5 + 1.5)")
end_cmd "fill $((X0 - 6)) $Y $((AE_Z - 1)) $((X0 + 40)) $((Y + 3)) $((AE_Z + 1)) minecraft:air"
# Old runs from earlier launches persist in the saved world, and an Enderman
# that spawns on the arena floor can wander into one of their mouths and ride
# it (run 51696668308 read the lane-0 20-tube exit 223.0,101.5,0.5 nine seconds
# after this leg's kill). Clear the whole y=101 carry layer of the arena so
# only this leg's entrance can pull anyone.
end_cmd "fill $((X0 - 6)) $Y -25 $((X0 + 70)) $((Y + 3)) 20 minecraft:air"
ctl wait 4 >/dev/null
build_run $AE_Z $AE_TUBES
# The readout's exit is the last finished ride in the process, whatever rode
# it: clear every non-player entity so no wandering mob riding an older run can
# overwrite it between this ride's end and the read (run 50957436979 read the
# lane-0 exit, a run built long before).
end_cmd "kill @e[type=!player]"
ctl wait 2 >/dev/null
stand_behind "$X0" $AE_Z
AE_TRACE=$SCRATCH/exit.tsv
# One ride traced a tick at a time through one ctl process (six reads a tick):
# "x ticks" per read, so no read is a process spawn apart from its neighbours.
sample_exit_run() { # sample_exit_run PAIRS
    local i
    {
        for i in $(seq 1 "$1"); do
            printf 'state\nstate\nstate\nstate\nstate\nstate\nwait 1\n'
        done
    } | "$CTL" --socket "$SOCK" script 2>/dev/null \
        | jq -r 'select(.player.position != null) | [.player.position[0], .ticks] | @tsv'
}
sample_exit_run 40 > "$AE_TRACE"
AE_MODE=drift
if [ "$SELFTEST" = 15 ]; then
    selftest_note "the traveller to stay at the far mouth instead of drifting on"
    AE_MODE=stay
fi
if ! ae_adv=$(python3 - "$AE_TRACE" "$AE_EXIT_X" "$AE_MODE" <<'PY'
import sys

rows = []
for line in open(sys.argv[1]):
    parts = line.split()
    if len(parts) == 2:
        rows.append((int(float(parts[1])), float(parts[0])))
exit_x, mode = float(sys.argv[2]), sys.argv[3]
# The last read of each tick is the position after that tick's move.
per_tick = {}
for tick, x in rows:
    per_tick[tick] = x
ticks = sorted(per_tick)
xs = [per_tick[tick] for tick in ticks]
arrival = next((i for i, x in enumerate(xs) if x >= exit_x - 0.05), None)
if arrival is None or arrival + 3 >= len(xs):
    last = xs[-1] if xs else "none"
    print(f"no sample reached the exit {exit_x} with three ticks after it (last x={last})", file=sys.stderr)
    sys.exit(2)
# Measured from the exit itself, so an arrival sample caught a tick late cannot
# undercount: the momentum only ever adds to the ride's final position.
advance = round(xs[arrival + 3] - exit_x, 4)
steps = [round(xs[i + 1] - xs[i], 4) for i in range(arrival, arrival + 3)]
print(f"arrival x={xs[arrival]:.4f}, steps={steps}, 3-tick advance={advance}", file=sys.stderr)
print(advance)
sys.exit(0 if (advance < 0.05 if mode == "stay" else advance >= 1.0) else 1)
PY
); then
    fail "leg AE: the three ticks after the far mouth advanced '$ae_adv' block(s), expected >= 1.0 (SELFTEST=15 expects < 0.05)"
fi
echo "  the three ticks after the far mouth: $ae_adv blocks"
# The readout: the exit point the ride ended at, and the velocity set there
# (a harness aid: neither is visible in any ctl reply). A fresh launch, so the
# readout's counter starts again.
SPEED_N=0
ae_read=$(speed_readout 0); SPEED_N=$(n_of "$ae_read")
ae_at=$(point "$ae_read" at)
ae_vel=$(point "$ae_read" exit)
ae_ok=$(word "$ae_read" ok)
echo "  readout: $ae_read"
python3 -c "
import sys
at = [float(v) for v in '$ae_at'.split(',')]
vel = [float(v) for v in '$ae_vel'.split(',')]
want_at = [$AE_EXIT_X, $Y + 0.5, $AE_Z + 0.5]
sys.exit(0 if '$ae_ok' == 'true'
         and all(abs(a - b) <= 1e-3 for a, b in zip(at, want_at))
         and all(abs(a - b) <= 1e-3 for a, b in zip(vel, [1.0, 0.0, 0.0])) else 1)" \
    || fail "the speed readout named exit=$ae_vel ok=$ae_ok at=$ae_at, expected [1,0,0] true at ($AE_EXIT_X, $((Y)).5, $((AE_Z))).5"

echo "== AF: a finished ride leaves a one-hit damage immunity =="
# The jar's finishTravel arms `hypertube_immunity` and writes LAST_TRAVEL_TIME =
# now + 2000 ms; ModServerEvents.onEntityHurt zeroes the first hit inside that
# window and clears the tag, and a hit on a rider is zeroed too. The run is
# built 9 blocks above the arena floor, so a rider leaving the far mouth is
# already falling: the landing is the window's first damage. Fall damage needs
# survival (a creative player takes none). The game's own hurt log names each
# hit's source and what it took (`ctl hurtlog`), which a health read alone
# cannot (a hit refused and a hit never dealt both leave the health equal).
AF_Z=-10
AF_H=110
AF_TUBES=30
AF_FAR=$((X0 + 1 + AF_TUBES))
AF_EXIT_X=$(python3 -c "print($AF_FAR + 0.5 + 1.5)")
AF_DROP=$(python3 -c "print($AF_H + 0.5)")
AF_AT=$(python3 -c "print($AF_Z + 0.5)")
health() { ctl state | jq -r '.server.health'; }
# The host player's hurts since the last call: "SOURCE TAKEN AMOUNT" per line
# (the log is drained by every call, so read it once per step).
take_hurts() { ctl hurtlog | jq -r '.players[0].hurts[]? | "\(.source) \(.taken) \(.amount)"'; }
# Whether a hurt list holds a hit of SOURCE that took more than 0.5: the
# fail-capable form (an immune hit takes 0).
took_damage() { # took_damage LIST SOURCE
    printf '%s\n' "$1" | SOURCE=$2 python3 -c '
import os, sys
source = os.environ["SOURCE"]
rows = [line.split() for line in sys.stdin if line.strip()]
sys.exit(0 if any(r[0] == source and float(r[1]) > 0.5 for r in rows) else 1)'
}
end_cmd "kill @e[type=!player]" >/dev/null 2>&1 || true
# A survival drop in the End: an Enderman that spawns between the kill and the
# second drop can slay the player, and a dead player logs no fall (measured at
# the c666da0 pin: 'Player43823 was slain by Enderman' at the after-window read).
# Peaceful removes hostile mobs and their attacks; fall damage is unaffected.
ctl command "difficulty peaceful" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl command "gamerule natural_health_regeneration false" >/dev/null
# A full pool whatever the earlier legs left: the two hurt drops must not kill.
ctl command "effect give @s minecraft:instant_health 1 4" >/dev/null
ctl wait 4 >/dev/null
take_hurts >/dev/null # the log starts empty for this leg
# Control: the same drop with no ride hurts (so the floor and the fall are real).
end_cmd "tp @s $AF_EXIT_X $AF_DROP $AF_AT"
ctl wait 60 >/dev/null
af_control=$(take_hurts)
echo "  control drop (no ride): ${af_control:-no hurt}"
took_damage "$af_control" minecraft:fall \
    || fail "the control drop took no fall damage ('$af_control'): the damage leg proves nothing"
# The hurt window the control left must pass before the ride's hit is measured.
ctl wait 25 >/dev/null
# The run at AF_H, with a platform under the mouth for the traveller.
end_cmd "fill $((X0 - 6)) $Y $((AF_Z - 3)) $((X0 + 40)) $((AF_H + 3)) $((AF_Z + 3)) minecraft:air"
ctl wait 4 >/dev/null
end_cmd "setblock $X0 $AF_H $AF_Z ${ENTRANCE_EAST}"
end_cmd "setblock $AF_FAR $AF_H $AF_Z ${ENTRANCE_WEST}"
end_cmd "fill $((X0 + 1)) $AF_H $AF_Z $((X0 + AF_TUBES)) $AF_H $AF_Z ${TUBE_EW}"
end_cmd "fill $((X0 - 3)) $((AF_H - 1)) $((AF_Z - 3)) $((X0 + 1)) $((AF_H - 1)) $((AF_Z + 3)) minecraft:stone"
ctl wait 4 >/dev/null
[ "$(entrance_read "$X0" "$AF_H" "$AF_Z")" = "$ENTRANCE_EAST" ] \
    || fail "the elevated entrance did not place at $X0,$AF_H,$AF_Z"
stand_behind "$X0" "$AF_Z" "$AF_H"
af_x=0
for _ in $(seq 1 30); do
    read -r af_x _ _ _ < <(sample)
    if python3 -c "import sys; sys.exit(0 if $af_x > $X0 + 0.4 else 1)"; then break; fi
    ctl wait 1 >/dev/null
done
python3 -c "import sys; sys.exit(0 if $af_x > $X0 + 0.4 else 1)" || fail "the elevated ride never started (x=$af_x)"
# The immunity readout, newest answer past LAST_N (the same wait shape as suction()).
immunity_readout() { # immunity_readout LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube immunity" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ seen=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the immunity readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
# Mid-ride: a hit on a rider is zeroed too (the jar's hasHyperTubeData branch).
take_hurts >/dev/null
ctl command "damage @s 5" >/dev/null
ctl wait 5 >/dev/null
af_probe=$(take_hurts)
probe_zero=$(printf '%s\n' "$af_probe" | python3 -c '
import sys
rows = [line.split() for line in sys.stdin if line.strip()]
print("yes" if rows and all(float(r[1]) == 0 for r in rows) else "no")')
echo "  mid-ride hit: ${af_probe:-no hurt} (immunity readout: $(immunity_readout 0))"
[ "$probe_zero" = yes ] || fail "the hit on a riding traveller was not zeroed ('$af_probe')"
# The ride ends and the rider falls from the far mouth onto the floor.
af_y=0
af_landed=no
for _ in $(seq 1 100); do
    read -r _ af_y _ _ < <(sample)
    if python3 -c "import sys; sys.exit(0 if $af_y < 102.0 else 1)"; then af_landed=yes; break; fi
    ctl wait 2 >/dev/null
done
[ "$af_landed" = yes ] || fail "the rider never fell from the far mouth (y=$af_y)"
ctl wait 10 >/dev/null
af_land=$(take_hurts)
# The fall may have landed in the probe's own drain on a slow runner: the two
# reads are one list for the fall assertions.
af_all=$(printf '%s\n%s\n' "$af_probe" "$af_land")
echo "  after the ride's drop: ${af_land:-no hurt}; health $(health)"
SHOT_DIR=${SHOT_DIR:-$SCRATCH/shots}
mkdir -p "$SHOT_DIR"
AF_SHOT="$SHOT_DIR/create_hypertube-immunity.png"
ctl screenshot "$AF_SHOT" >/dev/null
[ -s "$AF_SHOT" ] || fail "the immunity screenshot was not written"
# The landing is a fall that happened: a fall row must exist, and it must have
# taken nothing (the immunity) - SELFTEST=16 expects it to take damage instead.
printf '%s\n' "$af_all" | grep -q '^minecraft:fall ' \
    || fail "no fall hurt was logged after the ride ('$af_all')"
if [ "$SELFTEST" = 16 ]; then
    selftest_note "the first hit after a ride to land instead of being refused"
    took_damage "$af_all" minecraft:fall \
        || fail "leg AF: the ride's drop dealt no damage ('$af_all'; SELFTEST=16 expects it to hurt)"
else
    if took_damage "$af_all" minecraft:fall; then
        fail "the first hit after the ride was not refused ('$af_all')"
    fi
fi
# After the window the same drop hurts again (the immunity was one hit, not a
# permanent state).
ctl wait 45 >/dev/null
end_cmd "kill @e[type=!player]" >/dev/null 2>&1 || true
take_hurts >/dev/null
end_cmd "tp @s $AF_EXIT_X $AF_DROP $AF_AT"
ctl wait 60 >/dev/null
af_after=$(take_hurts)
echo "  drop after the window: ${af_after:-no hurt}"
took_damage "$af_after" minecraft:fall \
    || fail "the drop after the window took no fall damage ('$af_after')"
echo "  the ride's drop was refused and the same drop outside a ride hurt"
ctl command "difficulty normal" >/dev/null

echo "== AG: a travelling player breaks no block =="
# The jar's ModServerEvents.playerBreakBlock cancels every break of a player
# carrying the travel tag. The stone stands beside the run, in reach of the
# moving rider: the break attempted mid-ride must leave it, and the same break
# after the ride must take it.
ctl command "gamemode creative @s" >/dev/null
AG_Z=8
AG_TUBES=20
AG_X=$((X0 + 2))
end_cmd "fill $((X0 - 6)) $Y $((AG_Z - 1)) $((X0 + 40)) $((Y + 3)) $((AG_Z + 1)) minecraft:air"
ctl wait 4 >/dev/null
build_run $AG_Z "$AG_TUBES"
end_cmd "setblock $AG_X $Y $((AG_Z + 1)) minecraft:stone"
ctl wait 4 >/dev/null
[ "$(block_state "$AG_X" "$Y" "$((AG_Z + 1))")" = "minecraft:stone" ] \
    || fail "the break target did not place at $AG_X,$Y,$((AG_Z + 1))"
stand_behind "$X0" "$AG_Z"
ag_x=0
for _ in $(seq 1 30); do
    read -r ag_x _ _ _ < <(sample)
    if python3 -c "import sys; sys.exit(0 if $ag_x > $X0 + 0.4 else 1)"; then break; fi
    ctl wait 1 >/dev/null
done
python3 -c "import sys; sys.exit(0 if $ag_x > $X0 + 0.4 else 1)" || fail "the ride never started (x=$ag_x)"
# The break readout's counters, so a refused attempt is proven attempted (the
# ctl's own failure is not evidence the hook saw it).
breaks_of() { echo "$1" | sed -nE 's/.* breaks=([0-9]+)\/([0-9]+).*/\1 \2/p'; }
ag_i0=$(immunity_readout 0)
# The break attempt mid-ride: every packet is refused by the hook, so the ctl
# gives up (its timeout) instead of breaking the stone.
if ctl break "$AG_X" "$Y" "$((AG_Z + 1))" --timeout 2 >/dev/null 2>&1; then
    echo "  the break call returned success"
else
    echo "  the break call gave up (every attempt was refused)"
fi
ag_i1=$(immunity_readout "$(n_of "$ag_i0")")
read -r ag_r0 ag_a0 <<< "$(breaks_of "$ag_i0")"
read -r ag_r1 _ <<< "$(breaks_of "$ag_i1")"
echo "  mid-ride: $ag_i1 (breaks refused $ag_r0 -> $ag_r1)"
python3 -c "import sys; sys.exit(0 if $ag_r1 > $ag_r0 else 1)" \
    || fail "the break hook saw no refused break mid-ride ('$ag_i0' -> '$ag_i1')"
# The refusal is resent to the client a tick later: read the block after it.
ctl wait 5 >/dev/null
ag_riding=$(block_state "$AG_X" "$Y" "$((AG_Z + 1))")
read -r ag_x2 _ _ _ < <(sample)
echo "  riding at x=$ag_x2: the stone reads '$ag_riding'"
[ "$ag_riding" = "minecraft:stone" ] \
    || fail "a travelling player broke the stone at $AG_X,$Y,$((AG_Z + 1)) (reads '$ag_riding')"
# Control: after the ride the same player breaks the same stone.
read -r _ _ _ < <(settle 60)
ctl wait 45 >/dev/null
end_cmd "tp @s $((AG_X - 1)).5 $Y $((AG_Z + 2)).5"
ctl wait 10 >/dev/null
ctl break "$AG_X" "$Y" "$((AG_Z + 1))" >/dev/null
ctl wait 5 >/dev/null
ag_i2=$(immunity_readout "$(n_of "$ag_i1")")
read -r _ ag_a2 <<< "$(breaks_of "$ag_i2")"
echo "  after the ride: $ag_i2 (breaks allowed $ag_a0 -> $ag_a2)"
python3 -c "import sys; sys.exit(0 if $ag_a2 > $ag_a0 else 1)" \
    || fail "the break hook allowed no break after the ride ('$ag_i2')"
ag_after=$(block_state "$AG_X" "$Y" "$((AG_Z + 1))")
echo "  after the ride: the stone reads '$ag_after'"
[ "$ag_after" = "minecraft:air" ] \
    || fail "the stone at $AG_X,$Y,$((AG_Z + 1)) survived a break after the ride (reads '$ag_after')"
echo "  the break was refused mid-ride and taken after it"

echo "== AH: the entrance's open state while a traveller is pulled =="
# The jar's HyperEntranceBlockEntity.tick: OPEN is set from canOpen (a nearby
# living entity, and the entrance unlocked, the entity sneaking or already
# travelling) through level.setBlock(..., 3), and cleared when the mouth
# empties. A rider leaves the jar's 3-block nearby box about nine ticks after
# the pull starts, so the state is sampled every tick in ONE ctl process
# (`ctl script`), with the player's x beside each sample.
AH_Z=12
end_cmd "fill $((X0 - 6)) $Y $AH_Z $((X0 + 40)) $Y $AH_Z minecraft:air"
end_cmd "fill $((X0 - 6)) $((Y + 1)) $AH_Z $((X0 + 40)) $((Y + 3)) $AH_Z minecraft:air"
ctl wait 4 >/dev/null
build_run "$AH_Z" 20
ctl release >/dev/null 2>&1 || true
ctl wait 45 >/dev/null # the previous ride's re-entry guard
# The port's own write counters before this ride: they are cumulative over the
# process, so only their increase is this leg's.
open_readout() { # open_readout LAST_N
    local last=${1:-0} out="" n i
    ctl chat "/create_hypertube open" >/dev/null
    for i in $(seq 1 120); do
        ctl wait 1 >/dev/null
        out=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ open=.*' | head -n1 || true)
        [ -n "$out" ] || continue
        n=$(n_of "$out")
        [ -n "$n" ] || continue
        if [ "$n" -gt "$last" ]; then echo "$out"; return 0; fi
    done
    fail "the open readout did not answer past n=$last within 120 ticks (last seen: '$out')"
}
AH_PRE=$(open_readout 0)
echo "  before the ride: $AH_PRE"
stand_in_mouth "$X0" "$AH_Z"
AH_TRACE=$SCRATCH/open.tsv
: > "$AH_TRACE"
# Two block reads per tick (the open window is a few ticks wide), with the
# player's x beside them, all in ONE ctl process.
{
    for _ in $(seq 1 40); do
        printf 'block %s %s %s\nblock %s %s %s\nstate\nwait 1\n' "$X0" "$Y" "$AH_Z" "$X0" "$Y" "$AH_Z"
    done
} | "$CTL" --socket "$SOCK" script 2>/dev/null \
    | jq -r 'if (.state | type) == "string" and .loaded != null then "B \(.state)"
             elif .player.position != null then "P \(.player.position[0])"
             else empty end' >> "$AH_TRACE"
# The verdict: how many block reads were taken while the rider was still
# inside the jar's nearby box (6 wide, so within 3 of the entrance's centre)
# and read open=true, how far the ride got, and the last read's state.
AH_VERDICT=$(python3 - "$AH_TRACE" "$X0" <<'PY'
import sys
trace, x0 = sys.argv[1], float(sys.argv[2])
centre, half = x0 + 0.5, 3.0
near_open, max_x, last_open, last_x, x = 0, -1e9, None, None, None
for line in open(trace):
    parts = line.split()
    if not parts:
        continue
    if parts[0] == "B":
        is_open = ",open=true" in " ".join(parts[1:])
        if x is not None and abs(x - centre) <= half and is_open:
            near_open += 1
        last_open = is_open
    elif parts[0] == "P":
        x = float(parts[1])
        max_x = max(max_x, x)
        last_x = x
print(f"near_open={near_open} max_x={max_x:.3f} last_open={'true' if last_open else 'false'} last_x={last_x if last_x is not None else -1:.3f}")
PY
)
eval "$AH_VERDICT"
echo "  nearby reads with open=true: $near_open (ride reached x=$max_x; last read x=$last_x open=$last_open)"
python3 -c "import sys; sys.exit(0 if $max_x > $X0 + 1 else 1)" \
    || fail "leg AH: the ride never left the mouth (max x=$max_x)"
if [ "$SELFTEST" = 17 ]; then
    selftest_note "the closed state while the pull runs"
    [ "$near_open" = 0 ] \
        || fail "leg AH: the entrance read open=true while the pull ran (SELFTEST=17 expects the closed state)"
else
    [ "$near_open" -ge 1 ] \
        || fail "leg AH: the entrance never read open=true while the pull ran"
fi
[ "$last_open" = false ] \
    || fail "leg AH: the entrance was still open after the ride left its mouth (last read x=$last_x)"
# The readout: the port's own writes, once the mouth has emptied.
AH_READ=""
AH_N=$(n_of "$AH_PRE")
for _ in $(seq 1 10); do
    AH_READ=$(open_readout "$AH_N")
    AH_N=$(n_of "$AH_READ")
    [ "$(field "$AH_READ" open)" = 0 ] && break
    ctl wait 10 >/dev/null
done
echo "  readout: $AH_PRE -> $AH_READ"
[ "$(field "$AH_READ" opened)" -gt "$(field "$AH_PRE" opened)" ] \
    || fail "the readout counted no open write for this ride ('$AH_PRE' -> '$AH_READ')"
[ "$(field "$AH_READ" closed)" -gt "$(field "$AH_PRE" closed)" ] \
    || fail "the readout counted no close write for this ride ('$AH_PRE' -> '$AH_READ')"
[ "$(field "$AH_READ" open)" = 0 ] || fail "an entrance is still open with no traveller near it ('$AH_READ')"
echo "  the entrance opened while the traveller was near and closed when the mouth emptied"

echo "== AI: kinetic power and the accelerator =="
# The pin's `horizon:kinetic` rotation network: the accelerator is a consuming
# cog on its `facing` axis. Unpowered, `active=false` and the ride keeps 0.5 a
# tick; armed with a 64 rpm source on the same network, the accelerator reads
# active=true, `/create_hypertube speed` reports ride=0.8500 (travel_speed(64)/2
# = 0.35 added to 0.5), and the measured rate after it is 0.85.
AI_Z=15
AI_ACC=$((X0 + 8))
end_cmd "fill $((X0 - 6)) $Y $((AI_Z - 1)) $((X0 + 40)) $Y $((AI_Z + 1)) minecraft:air"
end_cmd "fill $((X0 - 6)) $((Y + 1)) $((AI_Z - 1)) $((X0 + 40)) $((Y + 3)) $((AI_Z + 1)) minecraft:air"
ctl wait 4 >/dev/null
end_cmd "setblock $X0 $Y $AI_Z ${ENTRANCE_EAST}"
ctl wait 2 >/dev/null
end_cmd "setblock $((X0 + 21)) $Y $AI_Z ${ENTRANCE_WEST}"
ctl wait 2 >/dev/null
end_cmd "fill $((X0 + 1)) $Y $AI_Z $((X0 + 20)) $Y $AI_Z ${TUBE_EW}"
ctl wait 2 >/dev/null
end_cmd "setblock $AI_ACC $Y $AI_Z ${ACCELERATOR_EAST}"
ctl wait 6 >/dev/null
AI_BEFORE=$(accelerator_read "$AI_ACC" "$Y" "$AI_Z")
echo "  unpowered accelerator: $AI_BEFORE"
[ "$AI_BEFORE" = "$ACCELERATOR_EAST" ] \
    || fail "the accelerator did not place at $AI_ACC,$Y,$AI_Z (got '$AI_BEFORE')"
[ "$(active_of "$(block_state "$AI_ACC" "$Y" "$AI_Z")")" = false ] \
    || fail "an unpowered accelerator read active=true"
# One ride's per-tick x rate from `MIN_X` onwards, sampled six times a tick in
# one ctl process: the distinct x values are whole-tick multiples of the speed.
ai_rate() { # ai_rate Z MIN_X
    local z=$1 min_x=$2 i x y zpos t out="$SCRATCH/ai-rate-$2.tsv"
    stand_behind "$X0" "$z"
    x=""
    for i in $(seq 1 80); do
        read -r x y zpos t < <(sample)
        if python3 -c "import sys; sys.exit(0 if $x > $min_x else 1)"; then break; fi
        ctl wait 1 >/dev/null
    done
    python3 -c "import sys; sys.exit(0 if $x > $min_x else 1)" \
        || fail "the ride never reached x>$min_x in lane $z (x=$x)"
    {
        for i in $(seq 1 10); do
            printf 'state\nstate\nstate\nstate\nstate\nstate\nwait 1\n'
        done
    } | "$CTL" --socket "$SOCK" script 2>/dev/null \
        | jq -r 'select(.player.position != null) | .player.position[0]' > "$out"
    python3 - "$out" <<'PY'
import sys

values = []
for line in open(sys.argv[1]):
    x = float(line)
    if not values or x != values[-1]:
        values.append(x)
steps = [round(b - a, 4) for a, b in zip(values, values[1:]) if b > a]
main = []
for step in steps:
    if step < 0.2:
        break
    main.append(step)
if len(main) < 3:
    print(f"  per-tick steps: {steps} (main phase {len(main)})", file=sys.stderr)
    sys.exit(1)
best, most = min(main), 0
for candidate in sorted(set(main)):
    near = sum(1 for s in main if abs(s / candidate - round(s / candidate)) < 0.05)
    if near > most or (near == most and candidate > best):
        best, most = candidate, near
print(f"  per-tick steps: {steps} (main phase {len(main)})", file=sys.stderr)
print(round(best, 4))
PY
} || fail "fewer than three per-tick steps past x=$min_x in lane $z"
ctl wait 45 >/dev/null # the previous ride's re-entry guard
# Control: unpowered, the accelerator does nothing.
AI_OFF=$(ai_rate "$AI_Z" $((X0 + 2)))
AI_OFF_READ=$(speed_readout "$SPEED_N")
SPEED_N=$(n_of "$AI_OFF_READ")
echo "  unpowered: rate=$AI_OFF $AI_OFF_READ"
python3 -c "import sys; sys.exit(0 if abs($AI_OFF - 0.5) <= 0.03 else 1)" \
    || fail "leg AI: an unpowered accelerator rode at $AI_OFF a tick, expected 0.5"
python3 -c "import sys; sys.exit(0 if abs(float('$(decimal_of "$AI_OFF_READ" ride)') - 0.5) <= 1e-3 else 1)" \
    || fail "leg AI: the unpowered readout did not name ride=0.5000 ('$AI_OFF_READ')"
[ "$(active_of "$(block_state "$AI_ACC" "$Y" "$AI_Z")")" = false ] \
    || fail "leg AI: the unpowered accelerator read active=true after the ride"
ctl wait 45 >/dev/null
# Arm a 64 rpm generator on `minecraft:redstone_block` above the accelerator:
# the pin's `kinetic_graph_at` walks the `horizon:kinetic` capability from the
# source shaft (Up) to the accelerator's cog (East) and resolves its speed.
end_cmd "setblock $AI_ACC $((Y + 1)) $AI_Z minecraft:redstone_block"
ctl wait 4 >/dev/null
ctl chat "/create_hypertube kinetic $AI_ACC $((Y + 1)) $AI_Z 64" >/dev/null
AI_KIN=""
for _ in $(seq 1 60); do
    ctl wait 1 >/dev/null
    AI_KIN=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ kinetic=.*' | tail -n1 || true)
    [ -n "$AI_KIN" ] && break
done
echo "  kinetic source: $AI_KIN"
python3 -c "import sys; sys.exit(0 if '$AI_KIN' != '' and abs(float('$(decimal_of "$AI_KIN" kinetic)') - 64.0) <= 0.2 else 1)" \
    || fail "leg AI: the pin's kinetic network did not resolve 64.0 at the source ('$AI_KIN')"
AI_ON=$(ai_rate "$AI_Z" $((AI_ACC + 1)))
AI_ON_READ=$(speed_readout "$SPEED_N")
SPEED_N=$(n_of "$AI_ON_READ")
AI_ACTIVE=$(active_of "$(block_state "$AI_ACC" "$Y" "$AI_Z")")
echo "  powered: rate=$AI_ON $AI_ON_READ active=$AI_ACTIVE"
python3 - "$AI_ON_READ" "$AI_ON" "$SELFTEST" <<'PY' \
    || fail "leg AI: the powered accelerator did not change the ride to 0.85 ('$AI_ON_READ', rate=$AI_ON, active=$AI_ACTIVE)"
import re, sys
line, rate, selftest = sys.argv[1], float(sys.argv[2]), sys.argv[3]
ride = float(re.search(r"ride=([-0-9.]+)", line).group(1))
kinetic = float(re.search(r"kinetic=([-0-9.]+)", line).group(1))
accel = int(re.search(r"accel=([0-9]+)", line).group(1))
expect = 0.5 if selftest == "18" else 0.85
if selftest == "18":
    print("(selftest: must fail) expecting the powered accelerator to leave the ride at 0.5")
if abs(rate - expect) > 0.03 or abs(ride - expect) > 1e-3 or abs(abs(kinetic) - 64.0) > 0.2 or accel < 1:
    sys.exit(1)
PY
[ "$AI_ACTIVE" = true ] \
    || fail "leg AI: the powered accelerator's active state stayed false"
ctl screenshot "$SHOT_DIR/create_hypertube-accelerator.png" >/dev/null
[ -s "$SHOT_DIR/create_hypertube-accelerator.png" ] \
    || fail "the accelerator screenshot was not written"
echo "  the accelerator joined the kinetic network and sped the rider from 0.5 to $AI_ON"

echo "== AJ: the stress-impact config keys stall an over-stressed kinetic network =="
# upstream ServerConfig.defineInRange("entranceStressImpact", 4.0, 0.0, 100.0)
# and acceleratorStressImpact. The config written here sets the accelerator to
# 200.0 against the harness source's 100 capacity: 200 > 100, so the pin's
# KineticGraph::resolve_at returns signed_speed_rpm 0 and the accelerator is
# inert (active=false), leaving the ride at the entrance's 0.5.
stop_game
write_config \
    'speedMultiplier = 1.0' \
    'entranceStressImpact = 4.0' \
    'acceleratorStressImpact = 200.0'
launch
end_cmd "fill $((X0 - 6)) $Y $((AI_Z - 1)) $((X0 + 40)) $Y $((AI_Z + 1)) minecraft:air"
end_cmd "fill $((X0 - 6)) $((Y + 1)) $((AI_Z - 1)) $((X0 + 40)) $((Y + 3)) $((AI_Z + 1)) minecraft:air"
ctl wait 4 >/dev/null
end_cmd "setblock $X0 $Y $AI_Z ${ENTRANCE_EAST}"
ctl wait 2 >/dev/null
end_cmd "setblock $((X0 + 21)) $Y $AI_Z ${ENTRANCE_WEST}"
ctl wait 2 >/dev/null
end_cmd "fill $((X0 + 1)) $Y $AI_Z $((X0 + 20)) $Y $AI_Z ${TUBE_EW}"
ctl wait 2 >/dev/null
end_cmd "setblock $AI_ACC $Y $AI_Z ${ACCELERATOR_EAST}"
ctl wait 6 >/dev/null
AJ_BEFORE=$(accelerator_read "$AI_ACC" "$Y" "$AI_Z")
[ "$AJ_BEFORE" = "$ACCELERATOR_EAST" ] \
    || fail "leg AJ: the accelerator did not place at $AI_ACC,$Y,$AI_Z (got '$AJ_BEFORE')"
[ "$(active_of "$(block_state "$AI_ACC" "$Y" "$AI_Z")")" = false ] \
    || fail "leg AJ: an unpowered accelerator read active=true before the source was armed"
end_cmd "setblock $AI_ACC $((Y + 1)) $AI_Z minecraft:redstone_block"
ctl wait 4 >/dev/null
ctl chat "/create_hypertube kinetic $AI_ACC $((Y + 1)) $AI_Z 64" >/dev/null
AJ_KIN=""
for _ in $(seq 1 60); do
    ctl wait 1 >/dev/null
    AJ_KIN=$(ctl messages 8 | jq -r '.chat[]' | grep -oE 'create_hypertube n=[0-9]+ kinetic=.*' | tail -n1 || true)
    [ -n "$AJ_KIN" ] && break
done
echo "  over-stressed source: $AJ_KIN"
[ -n "$AJ_KIN" ] || fail "leg AJ: the kinetic readout did not answer for the 64 rpm source"
AJ_RATE=$(ai_rate "$AI_Z" $((AI_ACC + 1)))
AJ_READ=$(speed_readout 0)
AJ_ACTIVE=$(active_of "$(block_state "$AI_ACC" "$Y" "$AI_Z")")
echo "  over-stressed: rate=$AJ_RATE $AJ_READ active=$AJ_ACTIVE"
if [ "$SELFTEST" = 19 ]; then
    selftest_note "the over-stressed accelerator to leave the ride at 0.5 a tick instead of the accelerated value"
fi
python3 - "$AJ_READ" "$AJ_RATE" "$AJ_ACTIVE" "$AJ_KIN" "$SELFTEST" <<'PY' \
    || fail "leg AJ: the stress-impact config did not stall the 100-capacity network (readout '$AJ_READ', rate=$AJ_RATE, active=$AJ_ACTIVE, source '$AJ_KIN')"
import re
import sys

line, rate, active, kin, selftest = (
    sys.argv[1],
    float(sys.argv[2]),
    sys.argv[3],
    sys.argv[4],
    sys.argv[5],
)
ride = float(re.search(r"ride=(-?[0-9.]+)", line).group(1))
kinetic = float(re.search(r"kinetic=(-?[0-9.]+)", line).group(1))
accel = int(re.search(r"accel=([0-9]+)", line).group(1))
resolved = float(re.search(r"kinetic=(-?[0-9.]+)", kin).group(1))
source = float(re.search(r"source=(-?[0-9.]+)", kin).group(1))
if selftest == "19":
    expect_rate, expect_ride, expect_active = 0.85, 0.8499, "true"
    expect_kinetic, expect_resolved, expect_accel = 64.0, 64.0, 1
else:
    expect_rate, expect_ride, expect_active = 0.5, 0.5, "false"
    expect_kinetic, expect_resolved, expect_accel = 0.0, 0.0, 0
if (
    abs(rate - expect_rate) > 0.03
    or abs(ride - expect_ride) > 1e-3
    or active != expect_active
    or abs(abs(kinetic) - abs(expect_kinetic)) > 0.2
    or abs(resolved - expect_resolved) > 0.2
    or abs(source - 64.0) > 0.2
    or (expect_accel == 0 and accel != 0)
    or (expect_accel == 1 and accel < 1)
):
    sys.exit(1)
PY
ctl screenshot "$SHOT_DIR/create_hypertube-stress.png" >/dev/null
[ -s "$SHOT_DIR/create_hypertube-stress.png" ] \
    || fail "the over-stressed accelerator screenshot was not written"
echo "  the stress-impact config stalled the network: active=$AJ_ACTIVE, ride=$AJ_RATE a tick"

echo "PASS: an entrance pulled the traveller into a straight run of $RUN_TUBES tubes and carried them at the jar's 0.5 blocks a tick to 1.5 blocks past the far entrance, an L run with a corner followed the turn to 1.5 blocks past its far entrance while the same run without the corner stopped at the corner, an entrance facing air and a lone tube moved nobody, a solid wall stopped the run, a placed entrance and tube took the facing and axis their placement gives them; a villager was pulled from the same mouth cell and rode the same run to the same exit, while a dropped item and a wither in a mouth cell stayed put (the jar's LivingEntity rule and its default blacklist) and a player holding sneak was refused until the sneak was released; both carried recipes crafted in a crafting table (16 tubes, 1 entrance) with their ingredients consumed and a wrong pattern crafted nothing; and both blocks broke in survival dropped one of themselves, and under the entity-list config a whitelisted villager was pulled while an unlisted cow stayed at its mouth, while under the tag modes a tagged cow rode and an untagged zombie and a blacklisted villager stayed; and the suction particle census grew while a traveller stood in an entrance's mouth and stayed still with the mouth empty; and the suction sound looped while a traveller stood in the mouth and stopped when it emptied, and the travelling sound played while the ride was under way and stopped when it ended, and holding the escape key ended a ride while it changed nothing with no ride under way, the escape leaving the traveller with the look's momentum ($w_adv blocks up over the three ticks after it); speedMultiplier 1.0 rode at $RATE_MEASURED_1X a tick while 2.0 rode at $RATE_MEASURED_2X (the jar multiplies the kinetic speed before its curve: 0.5667, not 1.0), and the corner's curved tube was drawn by the renderer (its samples on the bezier) while the straight model alone drew none; and the entrance's extra states followed: a tube in its mouth set has_block_in_front, a redstone edge toggled locked (powered tracking it), water flowing in waterlogged it, and a locked entrance took a sneaking traveller while an unlocked one took a standing one; and a walker was stopped by a tube's solid collision while the same run ridden carried the traveller through at $AB_RATE a tick with the ride's exclusions set on both halves; and an entrance's own collision reached 7 px toward its mouth: a walker was stopped at its face (x=$acx), the readout matched the jar's box, and the same walk with the entrance removed passed it (x=$acx2); and a finished ride left the traveller with the jar's exit momentum: it reached the far mouth's exit and the next three ticks carried it $ae_adv blocks further; and a finished ride left a one-hit damage immunity: the drop from its far mouth was logged as a fall that took nothing ('$af_land') while the same drop with no ride hurt ('$af_control') and a drop after the window hurt again ('$af_after'), and a travelling player's break of a stone beside the run was refused (the stone stayed) while the same break after the ride took it, and an entrance's open state followed its nearby traveller: open=true while the pull ran and open=false after the mouth emptied ($AH_READ); and the kinetic accelerator was inert when unpowered (active=false, $AI_OFF a tick) and sped the same ride to $AI_ON a tick with ride=0.8500 on the pin's 64 rpm network (active=true), while acceleratorStressImpact=200.0 over-stressed the same 100-capacity network: active=$AJ_ACTIVE with ride=$AJ_READ and $AJ_RATE a tick"
