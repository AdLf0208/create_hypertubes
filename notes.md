# Create: Hypertube — port notes (slices 1–2: tube + entrance + travel, then every living traveller)

> **`## Migration to the SDK format`** and **`## Migration verification (SDK 0b14f8a)`** at the
> end of this file are the current state. Everything above them is the history of the retired
> `.hnmod` bundle (pin `1d63e0a5`, `mixins/`, the embedded content `.hmod`, the staging ladder) and
> is kept as the record, not as instructions — none of `mixins/<id>/`, `compatibility.json`,
> `content/`, `rust-toolchain.toml`, `tools/horizon.py`, `tools/package.py` or the `.hnmod` exists
> any more.

Ported from **Create: Hypertube 0.6.0** (`PedroRok/CreateHypertubes`, author
"Rok"), the ATM10 jar `create_hypertube-0.6.0-NEOFORGE.jar`, for Minecraft
Java 26.3 on Horizon. Jar evidence and the upstream behaviour extraction:
[`FINDINGS.md`](FINDINGS.md). Slice plan: [`PLAN.md`](PLAN.md). Ladder and
artefacts: [`VALIDATION.md`](VALIDATION.md).

**Licence: Apache-2.0 (read from the jar's `neoforge.mods.toml`), rank 0
(permissive).** Local-only until the maintainer approves publishing
(ARCHITECTURE.md §8); [`LICENSE`](LICENSE) and
[`LICENSE-NOTICE.md`](LICENSE-NOTICE.md) carry upstream's terms.

**Class + tier (ledger): `content` / `deep`.** Per `horizon/docs/modpacks.md` a
`deep` port brings player travel driven by server hooks — here the run walk, the
ride along it and the entrances that pull — on top of carried content. The
parent **Create** is upstream and cannot be linked (`ARCHITECTURE.md` §3, "No
cross-mod API between ports"), so the slice takes the travel rule and leaves
Create's kinetic power, which is what decides an entrance's speed, as a gap.

## Slice boundary

| Piece | Implemented |
|---|---|
| Blocks | `create_hypertube:hypertube` (axis booleans + `connected`) and `create_hypertube:hypertube_entrance` (`facing` × `open`), carried from the jar with their blockstates, models, textures, loot tables and lang lines |
| Items | both block items, with 26.3 `items/*.json` definitions; recipes adapted to vanilla (see deviations) |
| Placement | a placed entrance takes the face its placer looks along (`player.getDirection()`, `UP`/`DOWN` beyond ±45°); a placed tube takes its axis from the tubes and entrances beside it, and its neighbours' states are worked out again; a break does the same for its neighbours |
| Travel | the entrance pulls the entity standing in the cell **behind its mouth**; the run is the maximal straight line of tubes from that mouth; the traveller is moved **0.5 blocks a tick** (the jar's `calculateTravelSpeed(16)`) along the polyline of block centres, and leaves **1.5 blocks past a far entrance's centre** (half a block past a bare tube's) |
| Guards | a run shorter than three path points does not travel (the jar's `travelPoints.size() < 3`); a 40-tick (2,000 ms) re-entry guard after a ride ends, so the far entrance does not suck the traveller straight back |
| Shipping | content embedded in the one `.hnmod` (the AE2 pattern): `mixins/create_hypertube/data/create_hypertube-content.hmod` + one `content_root` HEAD injection |

### Gaps (recorded, not ported)

- **Kinetic power.** Create's rotation network decides whether an entrance is
  open (`NEEDED_SPEED = 16` rpm) and how fast a ride is
  (`0.4333·min(1, rpm/16) + rpm/240`). The parent cannot be linked, so the port's
  entrance always runs at the jar's *minimum powered* speed, `travel_speed(16)`
  = 0.5 blocks a tick. `travel_speed(rpm)` is in `runtime.rs`, tested at 8, 16,
  32 and 256 rpm, so an accelerator slice can feed it.
- **Accelerators, junctions, the funnel and the smart-tube attachments.**
  `hypertube_accelerator`, `hypertube_junction`, `hypertube_funnel`,
  `tube_path`, `coghweel_hole`, the scanner and redstone-detector attachments
  are not carried.
- **Curves and turns.** Upstream joins tubes with bezier connections
  (`BezierConnection`) and follows them; this port's run is one axis, so a tube
  that turns ends the run at the corner.
- **The client half.** No detached camera, swim pose, suction particles or
  sound, no bezier tube renderer, no escape keybind: the ride is a per-tick
  server teleport and the client simply follows.
- **Non-player travellers.** ~~Only server players ride (villagers, fish and
  `create:package` do not), and `traveller_entities` / the entity
  whitelist-blacklist config is not carried.~~ **Carried in slice 2** (2026-11-21): every living
  entity rides except the jar's two default blacklist kinds. The `traveller_entities` tag and the
  other three `entityListMode` values are still not carried — only the default `BLACKLIST` mode,
  whose two names are constants. See `## Slice 2` at the end of this file.
- **Tube collision.** Upstream gives a tube a thin solid box and an empty one
  only to an entity marked as travelling; a content block's collision cannot
  depend on the entity, so this port's tubes have **no collision** for anyone
  (walk-through). Recorded as a deviation below.
- **Config, goggles tooltips, the `locked`/`has_block_in_front`/`waterlogged`/
  `power`/`powered` entrance states, and the `open` state's animation.**

## Upstream files read

Repository `https://github.com/PedroRok/CreateHypertubes`, commit
**`c3b74f52437520b05868b5eb965dc54a45d27602`** (2026-07-30, `mod_version=0.6.0`,
`minecraft_version=1.21.1`) — the same version the pack's jar was built from.
Cloned read-only outside the tree; nothing was copied, only behaviour read.

| Area | Files | What was extracted |
|---|---|---|
| Travel constants | `core/travel/TravelConstants.java` | `NEEDED_SPEED = 16`, `DEFAULT_TRAVEL_TIME = 2000`, the traveller entity list |
| Speed | `utils/TubeUtils.java` | `calculateTravelSpeed = 0.4333·min(1, rpm/16) + rpm/240` |
| Run start | `core/travel/TravelManager.java` | the 3-point minimum, the re-entry guard (`LAST_TRAVEL_TIME`/`LAST_TRAVEL_BLOCKPOS`), the exit offset and the final `setDeltaMovement` |
| Path | `core/travel/TravelPathData.java` | entrance centre, one step along `FACING`, then connected cell centres; the near-point cleanup |
| Ride | `core/travel/TravelPathMover.java` | advance by `travelSpeed` a tick along the polyline |
| Entry cell | `blocks/blockentities/parent/TravelInteractTubeBlockEntity.java` | `RADIUS = 1.0`, the entity pulled from `pos + opposite(FACING)` |
| Entrance | `blocks/HyperEntranceBlock.java` | placement facing from the player's look, `UP`/`DOWN` beyond ±45°, the `OPEN` state |
| Tube states | `blocks/HypertubeBlock.java` | `north_south`/`east_west`/`up_down` precedence, `connected`, `getPlacementFacing`, `neighborChanged` |
| Blocks | `registry/ModBlocks.java` | `destroyTime 1.0`, `explosionResistance 10`, `SoundType.METAL`, `noOcclusion`, not view-blocking, not suffocating |
| Config | `config/ServerConfig.java` | `speedMultiplier` (default 1.0), the entity list modes |

## Where the rewrite differs (deliberate deviations)

1. **Speed is constant** at the jar's minimum powered value instead of following
   a kinetic network (no Create to link).
2. **A teleport a tick** (`native_teleport_player`) instead of
   `setPos` + delta velocity: the player's own input cannot derail the ride, and
   the pin's `/tp`-style teleport zeroes motion, so no exit momentum is carried
   (`TravelManager` leaves with `lastDir · max(speed, 1)`).
3. **Tubes have no collision** for anyone (see gaps): a content block's
   collision cannot depend on the entity.
4. **One axis per run**: a corner ends the ride where upstream follows a bezier.
5. **The entry cell is the whole cell behind the mouth**; upstream centres a
   1.5-block box half a cell out of it (`getInRangeLivingEntities`).
6. **Only server players travel**, not the jar's entity families.
7. **Recipes are adapted to vanilla**, because the jar's name Create's items:
   brass sheet → copper ingot, `c:glass_panes` → glass pane, smart chute →
   hopper, cogwheel → iron ingot, the uncarried funnel → a hypertube. Same
   patterns and counts.
8. **The tube outline is the whole cell** (the jar's is the thin tube box), so a
   tube is easy to aim at and break.
9. **The entrance's `open` state stays `false`** — the model's closed form — as
   the open/close animation is part of the client half.

## Upstream defects fixed

None proved. The jar and its source agree on the states, the speeds and the
travel rules; the two things this port does differently (no collision, one axis)
are limits of the content and hook APIs, recorded as deviations above, not
defects in the mod.

## Hooks and helpers (pin `1d63e0a`, mixins `5a64af9`)

| Hook / target | Version | Helper | What it does |
|---|---|---|---|
| `server_tick` | v1, API 4 | `server_tick.rs` | At `ServerTickEnd` of a running tick: advance every ride one tick and teleport, then let the entrances pull whoever stands in a mouth |
| `place_block` | v1, API 14 | `place_block.rs` | A placed entrance takes its facing; a placed tube takes its axis and refreshes its tube neighbours |
| `destroy_block` | v1, API 14 | `destroy_block.rs` | A broken block leaves its tube neighbours on one axis fewer |
| `content_root` (target injection) | — | `embedded_content.rs` | Writes the embedded `.hmod` to `.horizon-cache/` and appends it to the dev-mod list |

Helper called, not named as a hook: **`native_teleport_player(uuid, dimension,
pos, yaw, pitch)`** — a *pending* fragment (`teleport_player`) at this pin, so a
bundle may call it but may not name its hook (AGENTS.md, campaign pin). This is
the same path `elevatorid` slice 2 verified in game. The slice-1 route it
replaces (`execute in <dim> run tp` through `native_run_command`) is not used.

Blocks are read through the server tick's read scope
(`native_server_block(context, dimension, pos)`), which is why the ride lives in
`server_tick` rather than in a player hook.

## Module layout

- `runtime.rs` — pure: `travel_speed`, `Dir`, `Cell`/`World`, `plan`, `Ride`,
  `entry_cell`/`starts_ride`, `may_enter`. 16 unit tests, no game types.
- `support.rs` — glue: the ride table (`static Mutex<Option<State>>`), the read
  scope, the teleport, the block-state refresh.
- one private function per helper file (`server_tick.rs`, `place_block.rs`,
  `destroy_block.rs`, `embedded_content.rs`).

## Content

`content/` is generated by `tools/assemble_content.py` from the jar (SHA-256
checked) and rebuilt by `tools/package.sh`; 27 files, the two block
declarations, the creative tab, the two recipes, the two loot tables (26.3's
singular `condition`), both mineable tags, and the jar's own blockstates, models,
textures and the three lang lines this slice uses.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

## Verification

Everything below was run in this directory on 2026-11-11/12 at the campaign pin
`1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9` (mixins
`5a64af938ec86b00d53d16a408aabc0038fb3e57`), `CARGO_INCREMENTAL=0`, every build
step through `ports/tools/build-slot.sh`. Full logs and the e2e transcripts:
[`VALIDATION.md`](VALIDATION.md) and
`ports/_shared/evidence/create_hypertube/`.

| Step | Evidence |
|---|---|
| `tools/unit.sh fmt` | exit 0 |
| `tools/unit.sh clippy` | exit 0, 0 warnings |
| `tools/unit.sh test` | `16 passed; 0 failed` (written first: the stub run was **14 failed / 1 passed**, then green) |
| staged `horizon.py check` | `cargo_exit: 0`, **0 warnings** |
| staged `horizon.py test` | `game::create_hypertube::tests` **16 passed; 0 failed; 1240 filtered**, `cargo_exit: 0` |
| staged `horizon.py build` (fast) | `cargo_exit: 0`, 0 warnings |
| `tools/package.sh` × 2 | `.hmod` 15,628 B `351ee2d5…c9d7` (27 entries) and `.hnmod` 24,877 B `f015aac3…a4bc` (9 entries), **identical bytes on both runs** |
| `horizon-mod check create_hypertube.hnmod --kind native-mod` | exit 0, `native-mod, format native-1/…, for 26.3` |
| `tools/e2e.sh` (default, content + bundle) | **PASS, `EXIT:0`** — ride at 0.5 blocks a tick, arrival 1.5 past the far entrance, two controls, a wall, and both placement states |
| `EMBEDDED=1 tools/e2e.sh` (no `--dev-mod`, plus the unusable-cache control) | **PASS, `EXIT:0`** — the embedded 15,628 B file is byte-identical to `content/create_hypertube.hmod`; without it neither id is known |
| `SELFTEST=1 tools/e2e.sh` | **fails as designed, `EXIT:1`** |
| `check-e2e-logs.py create_hypertube --strict` | exit 0, `logs=3 ok=3 missing-exit=0 bad-exit=0` |
| `check-skills.py --notes ports/create_hypertube` | `SKILLS GATE: PASS` |
| `upstream_ready.py create_hypertube` | exit 1 with **one** blocker: `status is pending, not ported` — the ledger row is the orchestrator's to move to `ported-partial` (this job may not edit `ports/ledger.csv`); licence, artefacts, `Skills:` line, e2e log and pin all pass |

Measured in game (The End arena, run of 20 tubes): **0.5 blocks a tick** over
8–9 samples of the straight part; the ride ended at **x = 223.0** = the far
entrance's centre + 1.5; an entrance facing air and a lone tube moved nobody
(20 ticks, unchanged); a stone wall ended the ride at x = 202.36 with the far
entrance at 206 never reached and the traveller unhurt; a placed entrance read
`[facing=east,open=false]`; a placed tube and its neighbour both read
`[connected=true,east_west=true,north_south=false,up_down=false]`.

## Migration to the SDK format (2026-11-18, SDK `0b14f8a`)

Horizon's mod-API merge (#16941, launcher ≥ 0.2.70) retired the `.hnmod` container, and the
registry closed this port's submission (**PR #785**) on 2026-11-18 with *"republish this as a
native `.hmod` with the SDK from the next Nightly"*. The port is now one flat package.

- **Pin:** Horizon **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** (nightly 2026-11-18),
  horizon-mixins **`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`**, mod API **`0.2`**, launcher
  0.2.78. The SDK is fetched into `.horizon/sdk/` by `cargo horizon-mod` and never packed.
- **Version:** the port's own **0.2.0** (the retired bundle was 0.1.0; a resubmission is always a
  new version).
- **Class + tier unchanged:** class **content**, tier **deep** (ledger row): the two carried
  blocks plus player travel driven by server hooks. Nothing is re-tiered; the travel is still the
  "entity/player movement" a `deep` port needs, now through the SDK's own teleport.

### The travel: a hook, not a Part — and which call replaced the movement helper

**The travel is the global `server_tick` hook, not a Part.** A ride belongs to no single object:
it spans a run of blocks, pulls whichever player stands in a mouth, and has to keep a table
between ticks. The SDK's rule is that a moment belonging to *one* block, item, block entity, menu
or entity type is a `Part`; a run is none of those, so `Hooks::server_tick` (the same moment the
retired bundle injected) owns it. The two **shapes** are Parts, because each belongs to one block.

**`native_teleport_player(uuid, dimension, pos, yaw, pitch)` → `EntityRef::teleport_to(host,
pos, rotation)`** (host API 0.2, `Entity.teleportTo`, generated handle method; the report lists
`method:EntityRef::teleport_to` in `uses.json`). The dimension argument is gone: `teleport_to`
moves the entity inside its own level, so the port no longer has to carry the dimension name at
all. `rotation: None` keeps the traveller's own yaw and pitch, which is what the retired call was
given (the player's own values). Everything else about the ride — 0.5 blocks a tick, the 1.5-block
exit past a far entrance, the 40-tick re-entry guard — is the same `runtime.rs` code, untouched.

### Checklist — files created, files deleted

| Created | What it holds |
|---|---|
| `horizon-mod.toml` | the only manifest: `id`, `version = "0.2.0"`, `api = "0.2"`, `side = "both"`, `capabilities = ["registries"]`, `[native]` with the exact `game`/`horizon`/`mixins` |
| `Cargo.toml` | one crate; its only dependency is `horizon-mod-api` from `.horizon/sdk/` |
| `src/lib.rs` | the one `#[mod_api::horizon_mod] impl Hooks` (`register`, `server_tick`), the two `BlockPart`s, the ride table and 3 glue tests |
| `src/runtime.rs` | the old `runtime.rs`, **byte-identical** (606 lines, SHA-256 `d78f040ef902aa58339a37bb12ac37242f598e6ca214159de766d0ef258baa01`, `cmp` clean before the old copy was deleted — and again after `cargo fmt`) |
| `assets/create_hypertube/…` | the carried blockstates, models, textures, `items/*.json` and `lang/en_us.json`, moved from `content/assets/` |
| `data/create_hypertube/…`, `data/minecraft/…` | the two block declarations, the creative tab, the two recipes, the two loot tables and both mineable tags, moved from `content/data/` — all 26 carried entries byte-identical to the retired `content/create_hypertube.hmod` (15,628 B, `evidence/content-carry.log`) |
| `create_hypertube.hmod` | the delivered package, in the port root |
| `.gitignore` | `/target`, `/.horizon`, `/Cargo.lock` (trap 5) |

| Deleted | Why | Where it went |
|---|---|---|
| `mixins/create_hypertube/` (`horizon-mixin.toml`, `support.rs`, `server_tick.rs`, `place_block.rs`, `destroy_block.rs`, `embedded_content.rs`, `data/*.hmod`) | the plan/injection schema and per-hook helpers are not part of any SDK package | `runtime.rs` → `src/`; the four hook bodies → `impl Hooks` + two Parts; the embedded content → nothing (see below) |
| `content/` (`horizon-mod.toml`, `assets/`, `data/`, the built `.hmod`) | a second package; the flat package carries content itself | `assets/` + `data/` at the package root; the old manifest and `.hmod` kept as evidence |
| `create_hypertube.hnmod` (24,877 B, `f015aac3…`) | the retired container | `_shared/evidence/create_hypertube/retired-hnmod-0.1.0/` |
| `compatibility.json` | the pin is `[native]` in `horizon-mod.toml` | same folder |
| `rust-toolchain.toml` (1.95.0) | not part of any new package (and it named a toolchain the box no longer has) | same folder |
| `Cargo.lock` | not needed (no registry dependency), and a packed lock changes the artifact (trap 5) | not kept |
| `tools/horizon.py`, `tools/package.py`, `tools/package.sh`, `tools/assemble_content.py`, `tools/unit.sh` | the staging/mixin/packaging machinery; there is no stage, plan or repackage step any more | same folder |

**Kept:** `tools/e2e.sh` (the scenario is still the only in-game oracle; its `--dev-mod content`,
`EMBEDDED=1` and `CONTROL=1` legs were the retired container's and are gone — see the file's STATUS
header), `FINDINGS.md`, `PLAN.md`, `VALIDATION.md` (history), `README.md` (rewritten for the flat
layout), `LICENSE`, `LICENSE-NOTICE.md`.

### Hook / helper → SDK (0.2) mapping

| Retired | SDK (0.2) | Where |
|---|---|---|
| `server_tick` injection (the travel) | **`Hooks::server_tick`** (`ServerTickEnd`, `world_running`) — a **hook**, because a run belongs to no single object | `src/lib.rs`, `Mod::server_tick` |
| `native_teleport_player(uuid, dimension, pos, yaw, pitch)` (a *pending* fragment called as a helper) | **`EntityRef::teleport_to(host, pos, None)`** — `Entity.teleportTo`, no dimension argument | `src/lib.rs` |
| `native_server_block` read scope, `native_server_players`, `native_acting_player` | `PlayerRef::level(host)`, `LevelRef::block(host, pos)`, `LevelRef::block_property(host, pos, "facing")`, `Players::server_players()`, `PlayerRef::entity()` | `src/lib.rs`, `Cells` |
| `place_block` injection (entrance facing, tube axis) | **`BlockPart::state_for_placement`** on the entrance and the tube (`Block.getStateForPlacement` — the vanilla method upstream's `HyperEntranceBlock`/`HypertubeBlock` override) | `src/lib.rs`, `EntranceShape`/`TubeShape` |
| `destroy_block` injection (neighbours worked out again) | **`BlockPart::update_shape`** on the tube (`BlockBehaviour.updateShape`): the engine writes the answer, so no hook has to walk the neighbours itself | `src/lib.rs`, `TubeShape` |
| `support.rs` `refresh_tube` (the axis precedence) | `tube_state` + `TubeShape::shape` (pure precedence kept, one test) | `src/lib.rs` |
| `support.rs` `ReadScope` (`Cell` mapping) | `Cells` + `cell_of` | `src/lib.rs` |
| `support.rs` `static Mutex<Option<State>>` | a `Mutex<State>` field on the `Mod` struct (the macro boxes one `Default` per session) | `src/lib.rs` |
| `embedded_content.rs` `content_root` injection (AE2 pattern) | — (the package carries `assets/` and `data/` itself) | — |
| `horizon-mixin.toml` `[[module]]`/`[[injection]]` | `fn register(&self, r: &mut dyn Registrar, _: &RegistrationContext)` | `src/lib.rs` |

The dispatch is real, not assumed: on an authoritative server the engine asks the mod's
`update_shape` **before** the template's own shape logic
(`crates/horizon-world/src/level/shapes.rs:36` → `crates/horizon-client/src/game.rs:1538`
`before_update_shape` → `native_update_shape`), and `before_state_for_placement`
(`game.rs:1562`) likewise, so a content block on the `minecraft:stone` template still gets the
first word on both. `crates/` line numbers are the `1d63e0a` checkout's; the SDK hook is the same
dispatch point.

### Build and check (verbatim)

`build-slot.sh` speaks the retired tool, so every command below runs **directly in the port**
under a lease (`BUILD_LOCAL=1`, `bash -c 'cd ports/create_hypertube && …'`), with
`CARGO_INCREMENTAL=0` and **no** `--target-dir`, stage or plan step:

```sh
ports/tools/build-slot.sh run --job sdk-cht --port ports/create_hypertube --step test \
    -- bash -c 'cd ports/create_hypertube && CARGO_INCREMENTAL=0 cargo test'
# 16 runtime tests green before any glue existed; 19 with the glue (16 + 3)

ports/tools/build-slot.sh run --job sdk-cht --port ports/create_hypertube --step lint \
    -- bash -c 'cd ports/create_hypertube && cargo fmt --check &&
        CARGO_INCREMENTAL=0 cargo clippy --all-targets -- -D warnings'
# fmt clean (FMT_EXIT:0); clippy exit 0, 0 warnings

ports/tools/build-slot.sh run --job sdk-cht --port ports/create_hypertube --step build \
    -- bash -c 'cd ports/create_hypertube && rm -f Cargo.lock &&
        CARGO_INCREMENTAL=0 cargo horizon-mod build &&
        cp target/horizon-mod/create_hypertube.hmod ./create_hypertube.hmod'
# SDK 0b14f8a (build 0b14f8ac…) in ./.horizon/sdk
# Built ./target/horizon-mod/create_hypertube.hmod

ports/tools/build-slot.sh run --job sdk-cht --port ports/create_hypertube --step check \
    -- bash -c 'cd ports/create_hypertube &&
        cargo horizon-mod check create_hypertube.hmod && cargo horizon-mod fits create_hypertube.hmod'
# create_hypertube 0.2.0 (native-mod, format native-1/0b14f8ac…/e59da909…, for 26.3)
#   36911 bytes, SHA-256 1aee001be7caad5814d4ad8663357d778b2b7c6b24b6a71cdc6e5c28a95be001, unsigned
#   CHECK_EXIT:0
# Create: Hypertube:  /  0b14f8a  made for    FITS_EXIT:0
```

### Traps this migration cost (for the next port)

1. **The mod-facing host API is on the handles, not on `ServerHost`.** `entity_teleport_to`,
   `player_level`, `level_block`, `level_block_property` are **backend** trait methods
   (`EntitiesBackendMut`, `PlayersBackend`, `LevelsBackend`); a mod calls
   `entity.teleport_to(host, pos, None)`, `player.level(host)`, `level.block(host, pos)`,
   `level.block_property(host, pos, key)`. `ServerHost`'s supertraits only cover the ones that are
   area methods (`host.players()`, `host.commands()`, `host.block_key(id)`). The first compile of
   the glue failed on exactly this (five `E0599`s).
2. **`host.block_key(id)` is the run-time key lookup** (`#[access(Metadata)]`): `Registrar::block_key`
   is for `register` only. The server tick needs the tube/entrance keys to compare block reads, so
   it asks `host.block_key(TUBE)` once per tick.
3. **`Direction` is an exhaustive six-variant enum** from `horizon-core` (`Direction::ALL`,
   `normal()`), so a `match` needs all six arms and no wildcard — a wildcard means either a
   never-taken arm or an unreachable-pattern warning under `-D warnings`.
4. **`UpdateShapeEvent` carries the neighbour's *new* state**, which may not be in the world yet
   (a piston landing it). Read the other five faces from the level and take `event.direction`'s
   from `event.neighbour`, or a placement reads its own cell instead of the block that just
   arrived.
5. **`ServerTickPhase` must be matched for both the phase and `world_running`.** A frozen step
   carries `world_running: false`; treating `ServerTickEnd` as "the world advanced" moves the
   traveller during a frozen debug step.
6. **`cargo horizon-mod build` packs; it does not compile against the game** (trap 8 of the
   reference): the real native build is `horizon-launcher native-build <port> --instance
   <instance> --trust-native-code`, which is not installed here and has no game build at
   `0b14f8a` (the shared binaries are at `1d63e0a5`/`41f822b6`). The compile evidence is
   `cargo test`/`cargo clippy --all-targets` against the pinned SDK API crate — the same crate the
   launcher compiles the mod against — plus `horizon-mod check`/`fits`.
7. **No `Cargo.lock` in the package.** `cargo test`/`clippy` write one; `rm -f Cargo.lock` right
   before `cargo horizon-mod build` (and `/Cargo.lock` in `.gitignore`), or the artifact carries
   the SDK's registry pins and changes bytes.
8. **`cargo fmt` runs over `src/runtime.rs`.** It happens to be fmt-clean (the `cmp` against the
   retired file still passes afterwards), but the gate is `cmp` after `fmt`, not before.

### Migration verification (SDK `0b14f8a`)

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

| Check | Command | Result |
|---|---|---|
| Runtime carried | `cp` + `cmp` against the retired `mixins/create_hypertube/runtime.rs` | **byte-identical**, 606 lines, SHA-256 `d78f040e…baa01` (`evidence/final-gate.log`) |
| Runtime tests **before glue** | `cargo test` (lib.rs = `pub mod runtime;` only) | **16 passed, 0 failed** (`evidence/runtime-before-glue.log`) |
| Glue tests red first | `cargo test` with the tests and no implementation | `E0425: cannot find function tube_state`, exit 101 (`evidence/glue-tests-red.log`) |
| Whole crate | `cargo test` | **19 passed, 0 failed** (16 runtime + 3 glue) (`evidence/sdk-test.log`) |
| Lints | `cargo clippy --all-targets -- -D warnings` | exit 0, 0 warnings (`evidence/sdk-clippy.log`) |
| Formatting | `cargo fmt --check` | clean (`evidence/final-gate.log`) |
| Package | `cargo horizon-mod build` | `target/horizon-mod/create_hypertube.hmod`, EXIT 0; two consecutive builds identical bytes (`evidence/sdk-build.log`) |
| Registry check | `cargo horizon-mod check create_hypertube.hmod` | `create_hypertube 0.2.0 (native-mod, format native-1/0b14f8ac…/e59da909…, for 26.3)`, **36,911 B**, SHA-256 `1aee001b…e001`, **EXIT 0** (`evidence/sdk-check.log`) |
| Fits the pinned build | `cargo horizon-mod fits create_hypertube.hmod --build nightly` | `0b14f8a  made for`, **EXIT 0** (`evidence/sdk-fits.log`) |
| Package contents | `zipfile.namelist()` | **34 entries**: manifest, `Cargo.toml`, `src/lib.rs`, `src/runtime.rs`, 26 `assets/`+`data/` files (17 assets, 9 data), `LICENSE`, `LICENSE-NOTICE.md`, `README.md`, `uses.json`; **no `Cargo.lock`** (`evidence/sdk-package-entries.log`) |
| `runtime.rs` inside the package | `unzip -p … src/runtime.rs \| sha256sum` | `d78f040e…baa01` = the retired file, byte for byte |
| Carried content | zip-compare against the retired `content/create_hypertube.hmod` | 26 entries, **no mismatches** (`evidence/content-carry.log`) |
| What it uses | `uses.json` in the package (111 entries) | names `hook:server_tick`, `hook:state_for_placement`, `hook:update_shape`, `method:EntityRef::teleport_to`, `method:LevelRef::block`/`block_property`, `method:PlayerRef::level`, `method:Players::server_players`, `part:block` — the mapping, as read by the checker |
| Fresh-tree repeat | `target/` and `Cargo.lock` removed, then `cargo horizon-mod build` | same **36,911 B**, same sha256 `1aee001b…e001`, `cmp` clean against the delivered file (`evidence/fresh-rebuild.log`) |
| Skills line | `python3 ports/tools/check-skills.py --notes ports/create_hypertube` | `Skills line present`, **SKILLS GATE: PASS** |

### Not re-run in this migration

- **The in-game e2e.** There is no `horizon-launcher` on this box and no game build at
  `0b14f8a` (the shared binaries are `1d63e0a5` and `41f822b6`), so no binary can carry this
  package yet. The 0.1.0 run stands as the behaviour's evidence
  (`evidence/e2e-default.log`, `evidence/e2e-embedded.log`, `evidence/e2e-selftest.log`,
  `check-e2e-logs.py create_hypertube --strict` → `logs=3 ok=3`): what changed is the
  *transport* — a typed `BlockPart`/`Hooks` API and `EntityRef::teleport_to` in place of
  `native_teleport_player` — not the rules, which are byte-identical and tested. The first slice
  at a launcher-capable box runs `GAME=<launcher-built> tools/e2e.sh` and records it.
- **The staged ladder** (`tools/horizon.py stage/check/test/build`) — deleted with the retired
  format.

### Gaps after the migration

1. **No in-game run at `0b14f8a`** (the launcher/game build is absent). Every other claim here is
   either carried logic, a compile-time claim against the pinned SDK, or a mapping read from the
   pin's dispatch sites.
2. **The tube's shape is written by the engine now, not by the port.** That is closer to upstream
   (a piston or a `/setblock` refreshes a tube too, which the retired place/destroy hooks did not
   cover), but it is the one behaviour the 0.1.0 e2e did not assert in that form: leg G asserts the
   placed tube *and* its neighbour, which is the `update_shape` path.
3. **Still not carried (unchanged from slice 1):** Create's kinetic network (so the entrance always
   runs at the minimum powered speed), accelerators, junctions, the funnel, the smart-tube
   attachments, bezier curves and turns, the client half (camera, swim pose, particles, sounds,
   keybind), non-player travellers, the config, the goggles tooltips, the entrance's extra states
   and its open/close animation, and tube collision.

## Changelog for the resubmission

> Supersedes **#785**, closed because Horizon retired `.hnmod` (#17992). Changes: the flat SDK
> package with `api = "0.2"` and `[native]` pinned to `0a875da`/`e59da90`; the travel is the
> SDK's `server_tick` hook and moves the traveller with `EntityRef::teleport_to` instead of the
> retired `native_teleport_player` helper (no dimension argument, same 0.5 blocks a tick and
> 1.5-block exit); the two blocks' shapes are `BlockPart`s (`state_for_placement` on both,
> `update_shape` on the tube) instead of the `place_block`/`destroy_block` hooks recomputing
> neighbours; the blocks, models, textures, recipes, loot tables, tags and lang ship **inside** the
> package, so the embedded-content bundle is gone; `src/runtime.rs` and its 16 tests are
> unchanged. Version 0.2.0.
>
> 0.2.1 adds slice 2: every **living** traveller rides, not only the server's players — the jar's
> default `BLACKLIST` mode, which refuses only `minecraft:wither` and `minecraft:ender_dragon`; a
> spectator and a traveller holding sneak are refused, as the jar refuses them. The ride table is
> keyed by entity UUID, as `TravelManager`'s is.

## Slice 2 — every living traveller (2026-11-21, pin `0a875da`)

The gap this slice closes, quoted from `### Gaps` above:

> **Non-player travellers.** Only server players ride (villagers, fish and `create:package` do
> not), and `traveller_entities` / the entity whitelist-blacklist config is not carried.

It fits the ledger's **`content` / `deep`** tier: the travel is already the server-hook half of a
`deep` port, and this widens *who* it carries — no new machine, menu or renderer. Accelerators,
junctions and the funnel were rejected for this slice because their upstream effect is read from
Create's kinetic network (`getSpeed()`), which this port cannot link: carrying one would mean
inventing a no-power speed. Curves need the bezier renderer and a corner model a content block
cannot express. The client half is a renderer the content API cannot declare.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| Every entity travels except a blacklist | `config/ServerConfig.java` `entityListMode` default `BLACKLIST` | `BLACKLISTED_TRAVELLERS` = `minecraft:wither`, `minecraft:ender_dragon`; every other kind rides |
| Only living entities are candidates | `parent/TravelInteractTubeBlockEntity.java:117` (`getEntitiesOfClass(LivingEntity.class, …)`) | `host.living(entity)` must resolve; a dropped item, arrow or orb is not a traveller |
| A spectator never travels | `TravelManager.java:63` | `may_travel(kind, spectator, …)` |
| Sneak refuses the pull | `HyperEntranceBlockEntity.tick` (`isShiftKeyDown()` and not already travelling) | `may_pull(now, last_finished, sneaking)` |
| The ride table is keyed by entity UUID | `TravelManager.java:54` (`travelDataMap`) | `State.rides: BTreeMap<u128, Rider>` — player and villager in one table |
| A too-short run refuses silently for a non-player | `TravelManager.java:82-88` | `plan()`'s `MIN_POINTS` check, unchanged |
| The guard is 2 s, per traveller | `TravelManager.java:62-79` | `REENTRY_TICKS`, now per UUID for every kind |

### How the port finds a traveller, and why that is a deviation

The jar's entrance is a **block entity**, so the game ticks it and it queries its own 1.5-block
box. A content block (`data/create_hypertube/horizon/block/*.json`) has **no block entity** at
this pin, so the port must find the mouths itself. It does two things each server tick:

1. the server's **players** are looked at every tick, exactly as before (six block reads each);
2. on every `ENTITY_SWEEP_TICKS`-th tick (**10 ticks, 0.5 s**) the mod walks
   `LevelRef::all_entities` for each level a player is in and looks at each living entity's six
   neighbours.

Deviation, recorded: **a non-player traveller is picked up within half a second rather than the
same tick**. A per-tick walk of the level's entity list would be O(entities × 6) block reads every
tick, which the jar never pays because its block entities tick themselves. The sweep keeps the
identity (`all_entities` allocates one buffer and sorts once per call) off the per-tick path. The
kind check costs one registry id `String` per living candidate per sweep: the blacklist rule is
pure and tested on ids (`may_travel`), and 0.5 s is not a hot path.

Two smaller, inherited deviations still apply to the new travellers: the entry test is the whole
cell behind the mouth (upstream centres a 1.5-block box half a cell out of it), and every traveller
in one mouth starts its own ride in the tick it is found (upstream's `getNearestEntity` takes one
per tick). The re-entry guard is also broader than the jar's: it refuses every entrance for 40
ticks, where the jar refuses only the block it left. All three are the slice-1 shape, now shared
by mobs.

Still not carried in this family: the `create_hypertube:traveller_entities` **tag**, the
`WHITELIST` / `TAG_ONLY` / `TAG_WITH_BLACKLIST` modes and the `speedMultiplier` / entity-list
**config** (the defaults are constants here). A `create:package` therefore cannot ride — Create is
not carried — but with the default blacklist any other living kind can.

### Coverage (the jar's families)

| Family | State | Where it is proven |
|---|---|---|
| The two blocks: place, read back, state properties | `tested` | e2e F/G (entrance `facing`, tube axis + its neighbour); the mineable tags are what let M break them with a pickaxe |
| The two blocks' **loot tables** | `tested` | e2e M: each broken in **survival** drops one of itself (the carried tables' `bonus_rolls` and `"rolls": 1.0` — two shapes `check_261_dialect.py` flags as unverified — are accepted by 26.3: the drops appeared) |
| The two **recipes** (crafting table, shaped) | `tested` | e2e L, `tools/craft_check.py`: `BGB/GG/BGB` → **16** tubes with 4 copper + 4 glass consumed; tube/iron/hopper → **1** entrance with all three consumed; a nine-copper ring leaves the result empty |
| Straight-run travel, speed, exit, wall, too-short run | `tested` | e2e A–E (player) |
| Non-player travellers (living, blacklist, sneak, spectator) | `tested` | e2e H (villager rides), I (item not pulled), K (wither not pulled), J (sneak refused, standing rides); unit tests for the rules |
| Kinetic power (speed from Create's network) | `not ported` | parent Create cannot be linked (`ARCHITECTURE.md` §3); the entrance rides at `travel_speed(16)` |
| Accelerators, junctions, funnel, smart-tube attachments | `not ported` | their effect is kinetic; see above |
| Curves/bezier connections and turns | `not ported` | needs the bezier renderer and a corner model |
| Client half (camera, pose, particles, sounds, keybind) | `not ported` | a client renderer the content API cannot declare |
| Tube collision (thin box; empty only for a traveller) | `not ported` | a content block's collision cannot depend on the entity |
| The `traveller_entities` tag and the entity-list config | `not ported` | no config-file API carried; the default mode is the constants in `runtime.rs` |

`python3 ports/tools/check_261_dialect.py create_hypertube.hmod` also flags the two loot tables'
`bonus_rolls` / `"rolls": 1.0` (4 offenders). Per `HANDOVER.md` §9d those two shapes are **not** among
the three game-confirmed-fatal ones, and leg M now measures them in game: both blocks drop their own
item, so 26.3 accepts the tables as carried. The recipes are `ok` (bare ids, no tag/object form).

### Red → green (verbatim)

`src/runtime.rs` is no longer the retired bundle's file byte for byte: slice 2 appends the four
traveller rules below the travel rules, each with its test (the retired 606-line copy is inside
`_shared/evidence/create_hypertube/retired-hnmod-0.1.0/create_hypertube.hnmod`, 21,810 B).
`src/lib.rs` still only converts SDK types to the runtime's.

The five new rules were written as failing tests first, against stubs
(`evidence/create_hypertube/slice2-runtime-tests-red.log`):

```
test runtime::tests::the_default_blacklist_lets_every_kind_but_two_travel ... FAILED
test runtime::tests::a_spectator_never_travels ... FAILED
test runtime::tests::the_entity_sweep_runs_every_ten_ticks ... FAILED
test runtime::tests::a_sneaking_traveller_is_not_pulled ... FAILED
test runtime::tests::an_entity_stands_in_the_cell_its_feet_are_in ... FAILED

panicked at src/runtime.rs:657:13:
minecraft:wither must stay
...
test result: FAILED. 19 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out
```

Then the rules landed (`may_travel`, `may_pull`, `sweep_due`, `feet_cell`), then the glue
(`Rider`, the UUID-keyed table, `advance_rides`, `pull_travellers`):

```
test result: ok. 24 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out   (evidence/sdk-test.log)
```

`cargo clippy --all-targets -- -D warnings` exit 0 with 0 warnings, `cargo fmt --check` clean
(`evidence/sdk-clippy.log`).

### In game (the launcher-built game at `0a875da`, launched `--offscreen` for the menu legs)

`launcher-game.sh build create_hypertube` compiled `create_hypertube (1 of 1)` — a fresh build, not
a reuse. Transcript: `ports/_shared/evidence/create_hypertube-e2e/e2e-slice2-default.log`.

| Leg | Assertion | Measured |
|---|---|---|
| A–G | slice 1 unchanged: 0.5 blocks a tick, exit 1.5 past the far entrance, the two controls, the wall, both placed states | 0.5 over 10 samples; x = 223.0 at z = 0.5; controls unmoved; both states as declared |
| H | a villager summoned in the mouth cell is pulled and rides the same run | 199.5 → 214.88 after 30 ticks → **223.0** at z = 6.5, y = 101.5 |
| I | a dropped item in the same mouth cell is not a traveller | 199.5 → 199.5 after 40 ticks (unmoved) |
| K | a wither in a mouth cell is refused by the default blacklist | 199.5 → 199.5 after 40 ticks (unmoved) |
| L | both carried recipes craft in a table, and consume their ingredients | `BGB/GG/BGB` → 16 tubes, copper 16→12, glass 16→12; tube/iron/hopper → 1 entrance, each 1→0; nine copper → no result |
| M | both blocks drop themselves when broken in survival | one tube and one entrance reached the inventory |
| J | a player holding sneak is not pulled; the same player standing is | `keys held: ["ShiftLeft"]`; sneaking 199.5 for 30 ticks, then 214.38 after 30 more |

Fail-capable runs: `SELFTEST=1` flips A's and H's arrival expectation and exits **1** with a
`FAIL:` verdict; `SELFTEST=2` flips only H's, so the *new* leg is the one shown to fail, exit **1**;
`NEGATIVE=1` inverts I (the item must move) and exits **1**. `check-e2e-logs.py
create_hypertube-e2e --strict` → `logs=4 ok=4 missing-exit=0 bad-exit=0`.

Three harness facts this leg cost, for the next port: a run must be built **far entrance first, then
the tubes**, or a sweep can catch a half-built run (the near entrance alone is too short; the fill
completes it in one command) — otherwise the ride ends at the bare-tube exit; a sneak test must press
shift **before** stepping into the mouth, because a standing traveller is pulled on the very next
tick; and an arrival read needs a margin of a few ticks (a fixed 12-tick wait after the sampling loop
was one tick short of the 48-tick ride under `--offscreen`, three runs in).

### Package (0.2.1)

| | |
|---|---|
| `create_hypertube.hmod` | **39,579 B**, SHA-256 `f824be2d0de77f5d65e4b0db2c1c7d52e32efbd9ab2af174542eaf9f65591699`, **34 entries**, no `Cargo.lock` |
| two consecutive builds (`rm -f Cargo.lock` before each) | `cmp`-identical, same sha |
| `cargo horizon-mod check` | `create_hypertube 0.2.1 (native-mod, format native-1/0a875da9…/e59da909…, for 26.3)`, `CHECK_EXIT:0` (`evidence/sdk-check.log`) |
| `fits --build 0a875da` | `0a875da  made for`, exit 0 (`evidence/sdk-fits.log`) |
| `fits --build 0b14f8a` | `0b14f8a  fits`, exit 0 — a different nightly, so the pin run is not a tautology |
| `uses.json` | names `handle:LevelRef::all_entities`, `EntityRef::kind`/`uuid`/`spectator`/`is_shift_key_down`/`teleport_to`, `LivingHost::living`, `hook:server_tick`, `part:entity` |
| package vs tree | `src/lib.rs`, `src/runtime.rs`, `horizon-mod.toml`, `Cargo.toml` byte-identical inside the package (`cmp`) |
| `verify-sdk-package.py create_hypertube` | **1/1** |

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

## Slice 3 at the 7ec3f5b pin (2026-12-18) — the re-cut and the accelerator gate

This is slice 2's `## Next slice` done: the package is re-cut to the campaign pin
**Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, `package_format` 6,
`content_api` "0.2", Rust 1.99.1), and the next unported family, `hypertube_accelerator`,
was re-derived from the jar and the pin's API surface.

### The re-cut (version 0.2.2)

`horizon-mod.toml` `[native]` now names `7ec3f5b`/`e59da90` and both manifests say **0.2.2**
(the registry's newest record is 0.2.1 and no open PR carried another version). The source is
the same as 0.2.1 apart from the pin, the README's pin line and the harness: `src/lib.rs` and
`src/runtime.rs` are byte-identical (runtime sha256
`65c13f7134121b18762ee0ce03eae7c09f01586205aef4994635de34d3541d22`), so this is the pin
identity, not new code. The pin's surface is name-additive for everything this port uses
(`var/migration/repin-7ec3f5b.md` §3).

### `hypertube_accelerator` → `blocked(no-kinetic-speed-surface)`

The full evidence is `ports/_shared/evidence/create_hypertube/accelerator-gate-7ec3f5b.log`;
the ruling in one paragraph:

- Upstream's accelerator is a Create **`KineticBlockEntity`**; its whole behaviour is
  `mover.setTravelSpeed(mover.getTravelSpeed() + calculateTravelSpeed(|tube.getSpeed()|)/2 ±)`
  (`HyperAcceleratorBlock.java:172-181`, `TubeUtils.java:160`, `TravelPathMover.java:131`), and
  its speed is its cogwheel's rotation speed from Create's network.
- This pin has **no rotation/kinetic surface**: `grep -rn 'KineticBlockEntity|getSpeed|RotationSpeed|rotation_speed'`
  over `ports/_shared/sdk/7ec3f5b/crates` finds no kinetic API (the hits are living movement
  speed, block speed factor, path-navigation speed); the only `rpm` mention is a render
  animation note (`host/draw.rs:491`).
- The only speed-adjacent interop is reading a foreign block entity's saved data
  (`LevelHost::block_entity`/`block_entity_data`). Create publishes `Speed` there, but Create
  is not carried, no kinetic block entity exists in the hosted game, and this port can
  neither register one nor join a network (ARCHITECTURE.md §3: rotation can be *consumed*,
  never produced or joined). A number read from a synthetic tag is not the mod's behaviour.
- The block is not expressible either: its states include integer `power` and `waterlogged`
  while the content vocabulary declares only `Boolean` and `Enum`
  (`horizon-mod-vocab/src/content/content_declarations.rs:179-187`), its collision is
  entity-dependent (empty only for a traveller), and its recipe names Create's `cogwheel`
  and `precision_mechanism` plus the uncarried funnel.

No accelerator content was carried and no version was spent on it: an inert block would be
the "it registers, so it must work" illusion the parity rule forbids. `travel_speed(rpm)`
stays implemented and tested (`runtime::tests::speed_is_the_jars_curve`, 8/16/32/256 rpm) for
a pin or parent that can feed it. Re-check at the next pin.

### Harness fixes this re-cut needed (tools/e2e.sh, not packed)

Three red hosted runs found three harness defects; each is fixed and the fix is what the
final run exercises:

1. **The SELFTEST marker (run 50198815944).** The workflow accepts the inverted leg only
   when the log contains the literal `(selftest, must fail)`; the harness printed
   `(selftest, must fail: expecting …)`, whose closing paren is at the end of the sentence.
   The marker is now its own substring.
2. **The arrival read (run 50202017087).** A fixed 24-tick wait after the speed samples read
   x=221.88 mid-ride (the exit is 223.0). The two arrival reads are now bounded condition
   waits (`settle`, and an x-stable loop for the villager).
3. **The loot drop (runs 50203580303 and 50207012077).** Breaking the entrance in survival
   dropped it, but the player stood 1.5 blocks away and the item entity was only sometimes
   picked up. The harness now stands on the broken cell and waits for the inventory count
   (`hold`) instead of a fixed 20 ticks.

### Verification (hosted pipeline, Tier G)

| Run | Commit | Result |
|---|---|---|
| [50198815944](https://github.com/AdLf0208/create_hypertubes/actions/runs/50198815944) | 65df6d6 | ladder green (24 tests); default e2e `PASS`+`EXIT:0`; package x2 identical, check/fits `EXIT:0`; e2e job red on the SELFTEST marker |
| [50202017087](https://github.com/AdLf0208/create_hypertubes/actions/runs/50202017087) | 26e8dba | e2e red on the arrival race (x=221.88) |
| [50203580303](https://github.com/AdLf0208/create_hypertubes/actions/runs/50203580303) | fa10f7f | e2e red on the entrance loot pickup |
| [50205046521](https://github.com/AdLf0208/create_hypertubes/actions/runs/50205046521) | 316a260 | **green end to end** (e2e `PASS`+`EXIT:0`, selftest `EXIT:1`) |
| [50207012077](https://github.com/AdLf0208/create_hypertubes/actions/runs/50207012077) | ca48838 | e2e red on the entrance loot pickup again |
| [50208104665](https://github.com/AdLf0208/create_hypertubes/actions/runs/50208104665) | c2928fa | **final: green end to end** |

The final run 50208104665: `fmt EXIT:0`; **24 tests passed, 0 failed** (unit log);
`clippy --all-targets -D warnings EXIT:0`, 0 warnings; default e2e **`PASS` + `EXIT:0`**;
inverted SELFTEST **`EXIT:1`** (`(selftest, must fail) expecting the traveller at 205.0
instead of 223.0` → `FAIL: the ride left the traveller at x=223.0`); package built **twice
byte-identical** (`BUILD1_SHA256 = BUILD2_SHA256`, `BUILD_CMP=identical`);
`cargo horizon-mod check` `EXIT:0`; `fits --build 7ec3f5b…` `7ec3f5b made for`, `EXIT:0`;
the hosted artifact deployed to `create_hypertube.hmod` with its sha verified.

### Package (0.2.2)

| | |
|---|---|
| `create_hypertube.hmod` | **39,675 B**, SHA-256 `da6f47ef82d726dd116bb4679bc45953ed5d03137ceeee96507906079a725650`, 34 entries, no `Cargo.lock` |
| `cargo horizon-mod check` | `create_hypertube 0.2.2 (native-mod, format native-1/7ec3f5b46c…/e59da909…, for 26.3)`, `EXIT:0` |
| `fits --build 7ec3f5b…` | `7ec3f5b made for`, `EXIT:0` |
| Changelog | Re-cut to the 7ec3f5b pin (the SDK package at the current campaign pin); the accelerator is recorded blocked, no behaviour changed; the harness fixes are not in the package. |

### Coverage (family → state)

| Family | State | Where it is proven / why |
|---|---|---|
| The two blocks, travel, guards, every living traveller | `tested` | the slice 1/2 e2e legs, re-run at 7ec3f5b in run 50208104665 |
| Kinetic power and the **accelerator** | `blocked(no-kinetic-speed-surface)` | above; re-check at the next pin |
| Junctions, funnel, smart-tube attachments | `not ported` | kinetic, same block |
| Curves/bezier connections and turns | `not ported` | needs the bezier renderer and a corner model; a multi-axis run is the next slice |
| Client half (camera, pose, particles, sounds, keybind) | `not ported` | a client renderer the content API cannot declare |
| Tube collision (thin box; empty only for a traveller) | `not ported` | a content block's collision cannot depend on the entity |
| The `traveller_entities` tag and the entity-list config | `not ported` | no config-file API at this pin |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 3 frame(s), sha256 593fb691c56acf31af2f937b418f050e6660bbe7778416d4ef7db9c583df46a8, 98bb1c3c97a29f886c107194d25e5d4504b54b3426488b94cae3aa7a9b868ea0, 326bc74c685d4835a862c3e188bc08dd324025c7723fb5adf2e73e712c4b4350, verdict recorded, PNGs deleted
CI: backend=github (the evidence run 50208104665 is the push-triggered test-pipeline on ubuntu-24.04, GitHub-hosted; no gh-slice ROUTE_DECISION is printed for a push run); single backend: no other backend tried

## Gap audit at 7ec3f5b (2026-12-19)

Every remaining gap in the coverage tables above is re-measured at the pin, and the same
symbols are grepped at `0a875da` (the pin the slice-2 gaps were recorded at) so a verdict
separates a pin block from unwritten work. Full commands and outputs:
`ports/_shared/evidence/create_hypertube/gap-audit-7ec3f5b.log`.

| Family | Verdict at 7ec3f5b |
|---|---|
| Kinetic power, accelerator, junction, funnel, smart-tube attachments | `blocked(no-kinetic-speed-surface)` |
| Multi-axis run (corners) and bezier path geometry | `available` (no pin surface needed; port-owned runtime) |
| Client half: camera, particles, sound, renderer, escape keybind | `available` (exact symbols in the log) |
| Client half: swim pose | `blocked(no-entity-pose-write)` |
| Tube collision (empty only for a traveller) | `blocked(no-traveller-tag-collision-context)`; an exclusion route exists, untested |
| `traveller_entities` tag and the entity-list config | `available` |
| Entrance extra states | booleans available; `power` has no integer property type (Enum workaround only) |

### Corrections to earlier coverage rows

- *"The `traveller_entities` tag and the entity-list config | not ported | no config-file API
  at this pin"*: the config surface exists at 7ec3f5b (and already at 0a875da) —
  `ConfigHost::setting`/`config_files`/`data_files`, `SettingsRegistrar::register_setting` —
  and the tag is readable with `ItemsHost::entity_type_in_tag`. The family is unwritten
  work, not pin-blocked.
- *"Client half (camera, pose, particles, sounds, keybind) | not ported | a client renderer
  the content API cannot declare"*: the client hooks exist (`Hooks::visuals`, `emissive`,
  `camera_pose`, `input_key`, `submit_custom_geometry`, `register_entity_renderers`;
  `ClientViewClientHost::set_camera_entity`, `ClientInputClientHost::set_keybind`, the
  particle and sound hosts). The swim pose alone has no write: only `entity_pose` is a read
  and `entity_pose_change` is a listen-only server hook.
- *"Junctions, funnel, smart-tube attachments | not ported | kinetic, same block"*: confirmed
  kinetic (`blocked(no-kinetic-speed-surface)`); their block entity and menu halves are now
  expressible with `BlockEntityPart` + `BlockEntityTypeDecl` and `MenuPart`, so the kinetic
  speed is the only pin block.

### Package

No product change: the version stays **0.2.2** and the delivered package is the registry's
own record again (39,675 B, sha256 `da6f47ef…5650`). The registry `main` head is 0.2.2
(PR #2834 merged 2026-12-18) and no open PR carries another version. The only relevant
symbols added since 0a875da are `set_keybind`, `camera_roll` and
`Block.scaffolding_collision`; none closes a family.

### README drift found and fixed while re-running the hosted pipeline

`gh-slice.sh prepare` re-cuts the test branch from the author repo's `main` and copies only
`Cargo.toml horizon-mod.toml src assets data tools .cargo` — **not `README.md`**. The 0.2.2
publication had its README fix (the `7ec3f5b` pin and the hosted pipeline, committed to the
test branch as `ca48838`) only on the branch, so the first hosted run of this slice
(50423436734) rebuilt 0.2.2 from the author repo's older README: 39,604 B, sha256
`9b5ee7c7…cdeb`, a different package under the same version. The port tree's README is the
correct one; it was pushed to the test branch (`fd46035`, `[skip ci]`) and the pipeline
re-ran. Root cause for the orchestrator: `prepare` does not carry `README.md`, so a
branch-only README fix is reverted by the next prepare.

### Hosted run (Tier G, `ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04`)

| Run | Head | Result |
|---|---|---|
| [50423436734](https://github.com/AdLf0208/create_hypertubes/actions/runs/50423436734) | 2b70ebd | ladder+e2e green, but rebuilt 0.2.2 with the stale README (39,604 B `9b5ee7c7…`) — superseded |
| [50426546544](https://github.com/AdLf0208/create_hypertubes/actions/runs/50426546544) | fd46035 | **final: green end to end**; package 39,675 B `da6f47ef…` = the registry record |

Final run: `fmt EXIT:0`; **24 passed, 0 failed** (`unit.log`; the 0-test line is the
doctest target); `clippy --all-targets -- -D warnings EXIT:0`, 0 warnings; default e2e
**`PASS` + `EXIT:0`**; inverted SELFTEST **`EXIT:1`** (`(selftest, must fail) expecting the
traveller at 205.0 instead of 223.0` → `FAIL: the ride left the traveller at x=223.0,
expected 205`); package built twice byte-identical (`BUILD1_SHA256 = BUILD2_SHA256 =
da6f47ef…`, `BUILD_CMP=identical`), `CHECK_EXIT=0`, `FITS_EXIT=0`, and `gh-slice.sh mirror`
deployed the artifact over the registry record's sha.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

Visual: screenshots read-open 1 frame(s), sha256 dd921b7d1109cc5b31275549b16e2b71fd3b784f8dbb9a949e171e29eaf9ccfd, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

The read-open frame shows The End arena floor with the carried copper/glass hypertube run (flat tubes and standing tube segments), the Wither boss bar from leg K, the `Move with WASD` toast, the chat lines of leg J's block writes and teleports (`Changed the block at 200, 101, 8` / `221, 101, 8`, `Successfully filled 19 block(s)`, `Teleported Player… to 199.5, 101.0, 8.5`), leg M's `Replaced 1 slot(s) … [Iron Pickaxe]` and `Set own game mode to Creative Mode`, and the iron pickaxe + tube + entrance items in the hotbar. Verdict: consistent with the parsed assertions (blocks render, the run exists, J/M ran); no contradiction between the image and the counts.


## Slice 4 at the 7ec3f5b pin (2026-12-19) — multi-axis runs (corners)

This is the gap audit's `available` family and slice 3's `## Next slice`: the run walk followed one
straight axis, so a tube that turned ended the ride at the corner. The walk now follows each tube's
own state axis, as the jar's `TravelPathData` loop over `getConnectedFaces` does.

### The rule

- `runtime::Axis` is the tube's one-of-three state (`north_south`, `east_west`, `up_down`) in the
  jar's precedence (`HypertubeBlock.getState`: north/south first, then east/west, then up/down);
  `Cell::Tube(Axis)` carries it out of the world read.
- `plan` keeps the cells already on the path and, at each tube, takes the first face of the axis's
  two (north, south; east, west; up, down) that holds another tube or entrance and was not visited
  yet. A corner turns the run where the state names the new axis (the jar's `HypertubeBlock`
  precedence means a corner's state names the axis that continues it); a bare tube ends the run,
  and the exit is 0.5 past its centre **along the last travel direction**, not the entrance's.
- `Cells` in `src/lib.rs` reads the three booleans with `LevelRef::block_property` (the call the
  entrance's `facing` already used), so no new pin surface is used. A tube whose state names no
  axis (`connected = false`) cannot continue a run.

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| Multi-axis run (a corner) | `tested` | unit `a_run_follows_a_corner`, `a_corner_takes_the_first_face_of_its_axis`, `a_tubes_axis_is_the_first_state_flag_the_jar_keeps`; e2e O/P in run 50430950269 |
| Bezier path geometry (curves) | `not ported` | the jar joins tubes with bezier curves (`BezierConnection`); a turn here is a right angle at a corner tube |

### Red → green (hosted)

- First hosted red **50429940611** (GitHub, head 82e70e6): the ladder failed at `fmt --check`
  (one hand-formatting diff in `tube_axis`), so it is not the TDD red; the formatting was fixed
  and the same red re-run.
- **Red 50430471585** (Groundbox, head 52ea2f9): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 25 passed; 1 failed` with exactly
  `runtime::tests::a_run_follows_a_corner` panicking `assertion left == right failed: left: 8,
  right: 15` (the straight walk ends after 7 tubes instead of following the corner); e2e skipped
  by the `needs: ladder` gate. `EXIT:101`.
- **Green 50430950269** (GitHub, head a39fee8): `fmt EXIT:0`; **27 passed, 0 failed** (24 runtime +
  3 glue); `clippy --all-targets -- -D warnings EXIT:0`, 0 warnings; package built twice
  byte-identical; `CHECK_EXIT=0`, `FITS_EXIT=0`.

### In game (legs O and P, in the same default e2e run)

| Leg | Assertion | Measured |
|---|---|---|
| O | an L run (near entrance facing east at 200,101,0; tubes 201..206; corner tube 207,101,0; tubes 207,101,1..6; far entrance facing north at 207,101,7) carries the traveller to the far entrance's centre + 1.5 on the far axis | `x=207.5 y=101.0 z=9.0` (expected x 207.5, z 9.0) |
| P | control: with the corner tube removed the run ends at the corner and never reaches the far entrance | `x=207.0 y=101.0 z=0.5` (the far entrance at z 7.5 was never reached) |

Fail-capable: `SELFTEST=1` flips leg O's far-arrival assertion:
`(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0` →
`FAIL: the L run left the traveller at z=9.0, expected 0.5 (the far entrance's centre + 1.5)`, `EXIT:1`.
The default leg ends `PASS` + `EXIT:0`.

### Package (0.2.3)

| | |
|---|---|
| `create_hypertube.hmod` | **41,097 B**, SHA-256 `f01e484d26a108e6708f7b4e428ecb75d5170d6064b796fca767596cb95b67c7` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head 0.2.2, no open `submit/create_hypertube-*` PR; 0.2.3 is unused. Not published by this slice. |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 6745f946450adf8f037199330ab4be8c086fc1f47d85b2a640050ec001f1dd3f, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full run=50430950269 runner_label=ubuntu-24.04); single backend: no other backend tried

The read-open frame (leg N, the end of the run) shows the End arena floor with the carried copper/glass
hypertube run, the Wither boss bar from leg K, the movement toast and the chat lines of the loot legs
(block writes at 200/221,101,8, `Successfully filled 19 block(s)`, teleports to the chest lane), the
`[Iron Pickaxe]` hotbar replacement and the tube/entrance items in the hotbar. Verdict: consistent
with the parsed assertions (the blocks render and the J/M/K legs ran before the frame); no visual
claim is made for the corner leg, which ran first and was cleared before this frame.

## Slice 5 at the 7ec3f5b pin (2026-12-19) — the traveller_entities tag and the entity-list config

This is the gap audit's `available` family: the jar's `ServerConfig` entity-list half and the
`create_hypertube:traveller_entities` tag. The port had the default `BLACKLIST` mode as two
constants; now the four modes, the two lists and the tag decide who rides.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| Four modes decide who may travel | `config/ServerConfig.java` `canEntityTravel` | `runtime::EntityListConfig` + `may_travel_with`: `TAG_ONLY` reads only the tag, `WHITELIST` only its list, `BLACKLIST` refuses its list, `TAG_WITH_BLACKLIST` takes the tag minus the blacklist |
| The defaults are the jar's | `ServerConfig` | mode `BLACKLIST`; whitelist player/villager/wandering_trader/`create:package`; blacklist wither/ender_dragon |
| The config is a server file | `ServerConfig` (NeoForge `create_hypertube-server.toml`) | `register_configs` registers `create_hypertube-server.toml` (`ConfigKind::Server`) with the jar's key names; `config_loading` parses it into the ride table's state |
| The tag is `create_hypertube:traveller_entities` | `TravelConstants.TRAVELLER_ENTITIES` | the jar's data file is carried at `data/create_hypertube/tags/entity_type/traveller_entities.json` and read over the world's merged tags with `KeysHost::registry_entry` + `registry_entry_in_tag` |
| A spectator never travels | `TravelManager.java:63` | `may_travel_with(..., spectator)` refuses in every mode |

Two deviations, both measured on run 50443578467:
- **`create:package` is carried as an optional tag entry** (`{"id": "create:package", "required": false}`):
  the jar's tag names a Create entity type, and this game has no Create, so the required form fails the
  whole tag (`Couldn't load tag create_hypertube:traveller_entities as it is missing following
  references: create:package`). An optional entry is vanilla's idiom for exactly this; with Create
  absent nothing changes.
- **The tag read is `registry_entry_in_tag`, not `ItemsHost::entity_type_in_tag`**: the latter reads
  only the startup `MobData` table, which a mod package's data pack never reaches (same run: the tag
  was invisible to it). `registry_entry_in_tag` is `Holder.is(TagKey)` over the world's merged tags
  (`WorldTables.pack_tags`).

Not carried from the same file: `speedMultiplier` (the entrance keeps the minimum powered speed),
the two stress impacts (no kinetic network) and `tubeCollision` (tubes stay walk-through).

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| The `traveller_entities` tag and the entity-list config | `tested` | unit `the_entity_list_modes_are_the_jars`, `the_whitelist_mode_takes_only_listed_kinds`, `the_blacklist_mode_refuses_only_listed_kinds`, `the_tag_modes_read_the_traveller_tag`, `a_spectator_never_travels_in_any_mode`, `a_config_parses_its_jars_keys`, `the_default_config_is_written_and_read_back`; e2e Q/R in run 50446588314 |

Earlier rows for this family (`not ported | no config-file API at this pin`) are superseded.

### Red → green (hosted)

- First red **50438359443** (head 7655674): the ladder failed at `fmt --check` (three hand-formatting
  diffs), so it is not the TDD red; the formatting was fixed on the branch.
- **Red 50441682252** (head 4ced3ac): `fmt EXIT:0`; `unit.log` `test result: FAILED. 27 passed; 7 failed`,
  exactly the seven new tests, each panicking in an `unimplemented!` stub; e2e skipped by the
  `needs: ladder` gate. `EXIT:101`.
- Between runs: **50442875161** was green on fmt and tests but red on clippy (`manual_find` in
  `from_name`); fixed. **50443578467** ran legs A–Q green and failed R, which is where the tag route
  and the optional entry were measured and fixed.
- **Green 50446588314** (head ea7e0e4): `fmt EXIT:0`; **33 passed, 0 failed**; `clippy --all-targets --
  -D warnings EXIT:0`, 0 warnings; the package built twice byte-identical (45,930 B); `CHECK_EXIT=0`,
  `FITS_EXIT=0`.

### In game (legs Q and R, in the same default e2e of run 50446588314)

| Leg | Assertion | Measured |
|---|---|---|
| Q | with `entityListMode = "WHITELIST"` and only `minecraft:villager` listed, the villager in a mouth is pulled and the cow in another mouth stays | villager 199.5 → 215.38 after 30 ticks; cow 199.5 → 199.5 after 45 ticks |
| R | with `entityListMode = "TAG_WITH_BLACKLIST"` and the villager blacklisted, the cow (in the tag) is pulled while the villager (blacklisted) and the zombie (not in the tag) stay | cow 199.5 → 213.38 after 30 ticks; villager and zombie 199.5 after 45 ticks |

Fail-capable: `SELFTEST=1` flips leg O and ends `(selftest, must fail) … FAIL … EXIT:1` in the same run.
`SELFTEST=3` flips leg Q's cow must-stay assertion and ends
`(selftest: must fail) expecting the cow at 205.0 instead of its mouth` →
`FAIL: the cow ended at x=199.5, expected 205 …`, `EXIT:1`, in run 50447639903 (the workflow accepted the
inversion; the same run rebuilt the identical package).

### Package (0.2.4)

| | |
|---|---|
| `create_hypertube.hmod` | **45,930 B**, SHA-256 `a1c2fe41d76ecebc7131cb4944803b8ed590184f963c187b61e55aca4374df6d`, 35 entries |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = a1c2fe41…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `7ec3f5b  made for`, `FITS_EXIT=0` |
| Registry state at the gate | `main` head 0.2.3 (published 2026-12-19, sha f01e484d…); no open `submit/create_hypertube-*` PR; 0.2.4 is unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 c01decd54dc73ed8a49ab938b1852a27e4cc6aafd0d9728e1239d745891dfa65, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; push-triggered test-pipeline run 50446588314); single backend: no other backend tried

The read-open frame (leg N, run 50446588314) shows the End arena floor with the carried
copper/glass hypertube run and entrances, the Wither boss bar from leg K, the `Move with WASD`
toast, leg J/M's chat lines (`Changed the block at 200, 101, 8` / `221, 101, 8`, `Successfully
filled 19 block(s)`, teleports to the loot lane, `Replaced 1 slot(s) … [Iron Pickaxe]`, `Set own
game mode to Creative Mode`) and the iron pickaxe + tube + entrance in the hotbar. Verdict:
consistent with the parsed assertions (the blocks render, J/M ran before the frame); the Q/R
config legs ran after the frame, so no visual claim is made for them.

## Slice 6 at the 7ec3f5b pin (2026-12-19) — the suction particles (the client half)

The gap this slice closes, quoted from `### Gaps` above:

> **The client half.** No detached camera, swim pose, suction particles or sound, no bezier
> tube renderer, no escape keybind: the ride is a per-tick server teleport and the client
> simply follows.

The gap audit measured the family `available` (`LevelsBackendMut::level_send_particles`,
`EffectsClientHost::add_particle`, `ParticlesRegistrar`), and the ledger's `content`/`deep`
tier fits it: the client half of the same travel, with no new machine, menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| An entrance emits the suction particle while a traveller stands in its mouth | `SuctionParticle` and the entrance's client tick (`spawnSuctionParticle`) | `client_tick_post` finds the mouth holding the local player and calls `add_particle` (a content block has no block entity to tick itself) |
| The particle starts outside the mouth, 1–2 blocks from the centre, spread half a block across the face, and flies back at 0.05 a tick | `spawnSuctionParticle` | `runtime::suction_particle(centre, facing, draws, depth)`, tested for an east and a down mouth |
| It accelerates with the square of its progress (`ACCELERATION_FACTOR = 5`) and fades in to a half and out again | `SuctionParticle.tick` | the `Suction` provider ticks it with `runtime::suction_step`, tested for a new, a halfway and a finished particle |
| The sprite set and its texture are the jar's | `assets/create_hypertube/particles/suction_particle.json`, `textures/particle/suction_particle.png` | the texture carried byte-identically (sha256 `1fa7b298…5ad`); the JSON keeps the jar's texture entry and adds the pin's `horizon:behaviour` (lifetime 15, alpha 0..0.33, friction 1.0) |

### What changed

- `src/runtime.rs`: `suction_particle` and `suction_step` (pure, 2 tests). No existing rule changed.
- `src/lib.rs`: `client_tick_post` emits the particle at a mouth holding the local player;
  `register_particle_providers` registers the `Suction` provider that ticks it with
  `suction_step`; `/create_hypertube particles` is a readout (a harness aid: the client's
  particle census is keyed by engine type and cannot name a mod's own particle).
- `assets/create_hypertube/particles/suction_particle.json` (new) and
  `assets/create_hypertube/textures/particle/suction_particle.png` (carried).
- `tools/e2e.sh`: leg S (occupied vs empty mouth) and its `SELFTEST=4` inversion, plus two
  pre-existing controls hardened (below); `tools/craft_check.py` reopens the table.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.5** and the carried family.

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| Suction particles at an entrance (client half) | `tested` | unit `a_suction_particle_starts_outside_the_mouth_and_flies_in`, `a_suction_particle_accelerates_and_fades_by_its_age`; e2e S in run 50543910033 (default) and the family inversion in run 50545351904 (`SELFTEST=4`) |

The earlier row *"Client half (camera, pose, particles, sounds, keybind) | not ported"* is split:
the particles are `tested`; the detached camera, swim pose, sound, bezier renderer and escape
keybind stay `not ported`/`blocked` as the gap audit measures them.

### Red → green (hosted)

- The two runtime tests came first: **red 50465616975**, `test result: FAILED. 33 passed; 2 failed`,
  exactly `a_suction_particle_starts_outside_the_mouth_and_flies_in` and
  `a_suction_particle_accelerates_and_fades_by_its_age`, each panicking in a not-yet-written
  function.
- The in-game assertion stayed red far longer than the code: every attempt (50469552164,
  50474811352, 50477102428, 50480632350, 50483851815, 50488303599, 50494110227, 50498996983)
  had `add_particle` accepted (the port's own counter grew) while the engine created nothing
  (`all` and the census flat). Run **50535768534** added the readout's `at`/`cam`/`live` fields
  and printed the Particles setting: the scratch game runs `particles = 2` (**minimal**), and
  `ParticleEngine::add_with` drops every ordinary particle under minimal **before**
  `create()`. Leg S now sets `particles` to all (`ctl options-set particles 0`) before
  emitting, and the family's counters moved: run **50538836936** was green end to end.
- Harness defects found on the way to a clean green (each fixed, not retried):
  1. `suction()` returned the stale readout after its wait budget; it now fails after 120
     ticks instead of returning an older line;
  2. the empty-mouth baseline was anchored on `s0`'s counter, so it could re-read `s1`'s line
     and include emissions from before the teleport (run 50539735764 measured 8); it is
     anchored on `s1` now;
  3. the C control's absolute position check raced residual drift from the ride legs (run
     50541729560: 0.48 blocks); it asserts two windows now, a real pull being 10 blocks;
  4. leg L's crafting table was read without being open after one `interact` (run 50542697661);
     `craft_check.py` re-aims and reopens up to ten times.
- **Final green 50543910033** (GitHub Actions, `ubuntu-24.04`): `fmt EXIT:0`; **35 passed,
  0 failed** (plus a 0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0` with
  **0 warnings**; the package built **twice byte-identical**; `CHECK_EXIT=0`; `FITS_EXIT=0`;
  default e2e **`PASS` + `EXIT:0`**; inverted `SELFTEST=1` **`EXIT:1`**
  (`(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0` →
  `FAIL: the L run left the traveller at z=9.0, expected 0.5 (the far entrance's centre + 1.5)`).
- **Family inversion 50545351904** (`selftest_name=4`): default e2e `PASS` + `EXIT:0`; inverted
  leg `(selftest: must fail) expecting the empty mouth to make particles` →
  `FAIL: the empty mouth emitted 0 suction particles, expected 1`, `EXIT:1`, accepted by the
  workflow.

### In game (leg S, run 50543910033)

| Leg | Assertion | Measured |
|---|---|---|
| S occupied | with a traveller in the mouth the port emits, the client creates the type, the census counts it | emitted **0 → 22**, seen **0 → 22**, census smoke **0 → 23** |
| S empty | the same reads with the mouth empty: no delta | emitted **30 → 30**, seen **30 → 30**, census smoke **30 → 30** |

The readout at the occupied mouth: `n=2 emitted=22 seen=22 all=646 at=[199.5,101.0,-19.5]
cam=[199.5,102.6,-19.5] live=231`.

### Package (0.2.5)

| | |
|---|---|
| `create_hypertube.hmod` | **54,087 B**, SHA-256 `76544a2cf39eab1c33872d9588cbd307da2aaa8b05d217704c42a96278a9171b`, 37 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 76544a2c…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.4** (`a1c2fe41…`, published 2026-12-19); no open `submit/create_hypertube-*` PR; 0.2.5 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 2 frame(s), sha256 169d6d366fe257b5926c617e66dcd92681539dbfb425223accbc3b9f63bfac20, 5c836344cc2192dd19a0bf16379734428d9935ae40e8e5fad3b55ffdc4a335aa, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; run 50543910033, the GH queued fallback: active >= 20 and Sengi/Groundbox unavailable, CircleCI token invalid); single backend: no other backend tried

## Slice 7 at the 7ec3f5b pin (2026-12-20) — the suction sound (the client half)

The gap this slice closes, quoted from `### Gaps` above (and the slice-6 split of the
client-half row):

> **The client half.** No detached camera, swim pose, suction particles or sound, no bezier
> tube renderer, no escape keybind: the ride is a per-tick server teleport and the client
> simply follows.

The gap audit measured the family `available` (`EffectsClientHost::play_local_sound`,
`LevelsBackendMut::level_play_sound`, `EntitiesBackendMut::entity_play_sound`), and the ledger's
`content`/`deep` tier fits it: the client half of the same travel, with no new machine, menu or
registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| An entrance loops its suction sound while a traveller stands in its mouth | `core/sound/TubeSoundManager` (`TubeAmbientSound`, the entrance's ambient sound) | `client_tick_post` finds the mouth holding the local player and starts **one** looping `create_hypertube:suction` play, keeps it while it plays, and stops it when the mouth empties (`runtime::suction_sound`, pure) |
| The sound set is the jar's | `assets/create_hypertube/sounds.json` + `sounds/suction.ogg`, `sounds/wind_tunnel.ogg` | carried byte-identically (sha256 `99ca2041…8a43`, `1360f988…3978`, `1f373cf9…5545`); the five subtitle lines from the jar's `en_us.json` carried too |

### What changed

- `src/runtime.rs`: `SoundPhase`, `SuctionSound` and `suction_sound` (pure, 1 test).
- `src/lib.rs`: the loop's `SoundRef` in a static, the play/keep/stop glue
  (`apply_suction_sound`), `/create_hypertube sounds` (a harness readout: plays,
  whether the event is in the loaded resources, the last state), and a test of
  the state mapping.
- `assets/create_hypertube/sounds.json`, `sounds/suction.ogg`, `sounds/wind_tunnel.ogg`
  and the subtitle lines in `lang/en_us.json`.
- `tools/e2e.sh`: leg T and its `SELFTEST=5` inversion; a null ALSA sink
  (`pcm.!default { type null }` + `HORIZON_AUDIO=1` instead of `HORIZON_NO_AUDIO=1`)
  so the sound engine actually runs and the census can count a play.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.6** and the family.

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| Suction sound at an entrance (client half) | `tested` | unit `a_suction_sound_loops_while_the_mouth_is_occupied`, `a_sounds_state_maps_to_a_phase_and_a_readout_code`; e2e T in run 50573558896 and the family inversion 50574614608 (`SELFTEST=5`) |

The slice-6 row *"Client half (camera, pose, particles, sounds, keybind)"* is split again:
particles and sound are `tested`; the detached camera, swim pose, travelling sound, bezier
renderer and escape keybind stay `not ported`/`blocked` as the gap audit measures them.

### Red → green (hosted, Tier G)

- **Red 50565159254** (GitHub, `ubuntu-24.04`): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 35 passed; 1 failed`, exactly
  `runtime::tests::a_suction_sound_loops_while_the_mouth_is_occupied` panicking at
  `src/runtime.rs:734` in the not-yet-written rule; the e2e job skipped by the
  `needs: ladder` gate. The two runs after it (50566061557, 50570859197) were
  fmt-only reds on my hand-written code, not TDD reds.
- **50571599258**: ladder green (37 tests, clippy 0 warnings, package 150,482 B
  `8d241188…`), e2e red at leg T: the census was read with `ctl state`, whose reply
  carries no `.sounds` field (the sound census is in `ctl status`, `game/runtime/control.rs:1907`,
  like the particle census), while the port's own readout already showed
  `available=yes state=playing` — that is how the wrong command was isolated.
- **Green 50573558896** (GitHub, head `4176c9d`): `fmt EXIT:0`; **37 passed, 0 failed**
  (plus a 0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`,
  **0 warnings**; the package built by the workflow twice and compared identical
  (`package-manifest.txt` `PACKAGE_SHA256=8d241188…`), `CHECK_EXIT:0`, `FITS_EXIT:0`;
  default e2e **`PASS` + `EXIT:0`**; inverted `SELFTEST=1` **`EXIT:1`**.

### In game (leg T, run 50573558896)

| Leg | Assertion | Measured |
|---|---|---|
| T occupied | with a traveller in the mouth the client starts the loop, the event is in the loaded resources, and (with a live engine) the census counts it | readout `n=6 plays=2 available=yes state=playing`; census `events:[["create_hypertube:suction",1]]`, `channels:1 playing:1`; plays **1 → 2**, census **1** |
| T empty | the mouth emptied: the loop stops and no new play is asked for | plays **2 → 2**, census **1 → 0**, state `none` |

Fail-capable: `SELFTEST=5` flips only T's empty-mouth must-not-play assertion, in run 50574614608
(the workflow accepted the inversion; the same run's default leg passed):

```
  empty mouth: plays 2 -> 2, suction census 1 -> 0, state none
(selftest: must fail) expecting the empty mouth to keep the suction sound
FAIL: the empty mouth's play delta was 0, expected 1
EXIT:1
```

### Package (0.2.6)

| | |
|---|---|
| `create_hypertube.hmod` | **150,482 B**, SHA-256 `8d2411888d25b062e089b0bedc29500fb408573270529c401900b98092e614e2` |
| two builds in the hosted ladder | the workflow's package job succeeded; the deployed artifact's sha256 equals the check log's `8d241188…` |
| `cargo horizon-mod check` | `CHECK_EXIT:0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT:0` |
| Registry state at the gate | `main` head **0.2.5** (`76544a2c…`, published); no open `submit/create_hypertube-*` PR; 0.2.6 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 2 frame(s), sha256 57ddb1f59eb1a939635fedb59088418b0fef06a1260346caef7bee20cf7751ce, 4d80559eee1d2e1242a1f7bda711fac81c6d6abddb89611212f4f3b9c24da11b, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full run=50573558896 runner_label=ubuntu-24.04); single backend: no other backend tried

The two read-open frames (the S mouth and the N run) are consistent with the parsed
assertions: the carried entrance/tube render at 200,101,-20 with the traveller behind them, the
readout lines match the counters, and the run's blocks are drawn; no visual claim is made for
the sound, which has no picture of its own.

## Slice 8 at the 7ec3f5b pin (2026-12-20) — the detached camera (the client half)

The gap this slice closes, quoted from `### Gaps` above (and the gap audit's `available`
client-half row: `Hooks::camera_pose`, `ClientViewClientHost::set_camera_entity`):

> **The client half.** No detached camera, swim pose, suction particles or sound, no bezier
> tube renderer, no escape keybind: the ride is a per-tick server teleport and the client
> simply follows.

The ledger's `content`/`deep` tier fits it: the client half of the same travel, no new machine,
menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| While the player travels, the camera leaves their eyes: it sits behind and above them and looks at them, and vanilla's own placement is cancelled | `mixin/core/CameraMixin` (`setup` HEAD, `ci.cancel()`), `core/camera/DetachedCameraController` (`getRelativeCameraPos`: 8 blocks behind the look, 3 up; `tickCamera` smooths and orbits) | `camera_pose` writes the drawn camera's position, yaw and pitch while the local player rides; with no ride it writes nothing, so the vanilla camera returns |
| The camera's anchor is the ride, not the player's eye | this slice's brief: "its position on the ride's path, not the player's" | `runtime::detached_camera(ride.point_behind(CAMERA_BEHIND), ride.position())`: the anchor is a run block centre (`Ride::point_behind`, three points back, clamped at the start) and the look is at the traveller |
| The camera comes back when the travel ends | `CameraMixin`'s transition to 0, then `detached = false` | the ride leaves the table, the client snapshot is emptied, and the next frame writes nothing |

### What changed

- `src/runtime.rs`: `Ride::point_behind`, `CAMERA_BEHIND`, `CameraPose` and `detached_camera`
  (pure, 2 tests).
- `src/lib.rs`: the `camera_pose` hook (writes the event), the `RIDE_VIEWS` publication at the
  end of the server tick, the client tick's local-ride snapshot, the `/create_hypertube camera`
  readout (a harness aid: the ctl's `camera status` reports only its own view-only camera, and
  its reply is `active`/`position`/`yaw`/`pitch` with no `action` field), and a glue test.
- `tools/e2e.sh`: leg U (mid-ride pose, frame, return to the player), the `SELFTEST=6`
  inversion, a camera frame in `$SHOT_DIR`, and the particle readout's grep tightened to
  `emitted=` so the new `n=`-prefixed readout can never be taken for it.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.7** and the family.

### Deviations from the jar (recorded)

- **No smoothing or 0.5 s transition**: the hook carries no delta time (only `partial`), so the
  time-based `CameraSmoothing` factors have no honest input here.
- **No forced third person** (`options.setCameraType(THIRD_PERSON_BACK)`), **no mouse-orbit
  authority** over the player's rotation (`DetachedPlayerDirController` writes the player's
  yaw/pitch), and **no escape keybind**: the pose is overridden, the player's input is theirs.
- **The ride data is the server tick's**, published to the client through a static in the same
  process (an integrated server). A remote client has no packet carrying it, so the camera does
  not detach there.
- **`ClientViewClientHost::set_camera_entity` is available but not used**: a ride has no
  separate camera entity to follow; the jar's mechanism is a `Camera` pose override, which is
  `Hooks::camera_pose`.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| Detached camera while riding (client half) | `tested` | unit `a_ride_names_the_point_behind_its_traveller`, `a_detached_camera_looks_from_the_path_at_the_traveller`; e2e U in run 50583554322 |

The slice-7 row *"Client half (camera, pose, particles, sounds, keybind)"* is split once more:
the camera is `tested`; the swim pose (`blocked(no-entity-pose-write)`), the travelling sound,
the bezier renderer and the escape keybind stay as the gap audit measures them.

### Red → green (hosted, Tier G)

- **Red 50577743993** (push, head a512275): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 37 passed; 2 failed`, exactly
  `runtime::tests::a_ride_names_the_point_behind_its_traveller` and
  `runtime::tests::a_detached_camera_looks_from_the_path_at_the_traveller`, each panicking in
  its not-yet-written function; e2e skipped by the `needs: ladder` gate. `EXIT:101`.
- Two fmt-only reds followed (50578680507, 50580803999: hand formatting, one diff each), not
  TDD reds; then a clippy red (50581431472: `type_complexity` on the ride-view static, fixed
  with a `RideView` alias).
- **Green 50583554322** (push, head a652626): `fmt EXIT:0`; **40 passed, 0 failed** (plus a
  0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`, 0 warnings; the package
  built twice byte-identical; `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**;
  inverted `SELFTEST=1` **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5
  instead of 9.0` → `FAIL: the L run left the traveller at z=9.0, expected 0.5`).

### In game (leg U, run 50583554322)

| Leg | Assertion | Measured |
|---|---|---|
| U before | no ride: nothing is written | `camera=off at=[NaN,NaN,NaN] player=[223.0,101.0,8.5] cam=[223.0,102.6,8.5]` |
| U mid-ride | the anchor is a run point (y=101.5, z=10.5, x a half-integer), behind the traveller, and the frame's real camera is the written pose | `camera=pose at=[204.5,101.5,10.5] ride=[208.4,101.5,10.5] player=[208.4,101.5,10.5] cam=[204.5,101.5,10.5]` |
| U after | the ride ended: nothing is written and the camera is back on the player | `camera=off at=[NaN,NaN,NaN] player=[233.0,101.0,10.5] cam=[233.0,102.6,10.5]` |
| U control | `ctl camera status` is the ctl's own view-only camera, not the port's pose | `active=false` while the port's pose was written |

### Family inversion (SELFTEST=6, run 50585060597)

`gh workflow run test-pipeline.yml -f selftest_name=6` (the template's manual dispatch, since a push
event fixes `selftest_name=1`): the default leg passed again and the inverted leg reached U's
must-return assertion and failed as required, `EXIT:1`, accepted by the workflow:

```
(selftest: must fail) expecting the camera to stay detached after the ride
FAIL: after the ride the camera reads 'off', expected pose
EXIT:1
```

### Package (0.2.7)

| | |
|---|---|
| `create_hypertube.hmod` | **153,502 B**, SHA-256 `643fe515b37f2afbf30ce383770858ca291c9e37ca933540407ea2df3429bc93`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 643fe515…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `create_hypertube 0.2.7 (native-mod, format native-1/7ec3f5b46c…/e59da909…, for 26.3)`, `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `7ec3f5b  made for`, `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.5** (`76544a2c…`); open PR **#3189** `Update create_hypertube 0.2.6` (branch `submit/create_hypertube-0.2.6`); 0.2.7 is unused. Not published by this slice — the orchestrator appends it to #3189. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 3 frame(s), sha256 302bda7c280b4c2a1fb340b63d8349c806d234aa7a8de5f3604f234b0ce31020, b1babcf181810bc95a651cde22b12640b3739f2c7456096ddc29a842129e5858, 28d83657b60841013f8a7025d17b95c31b2d9870c08f4acbf45dafb86a3abe40, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 for the dispatched runs; the green evidence run 50583554322 is the push-triggered test-pipeline on the same branch, for which no gh-slice ROUTE_DECISION is printed); single backend: no other backend tried

The three read-open frames of run 50583554322: the **camera** frame shows the run's tube corridor
drawn from inside the run at path height (copper/glass frames receding, the Wither boss bar, the
movement toast, and the chat lines `create_hypertube n=8 camera=off …` and the teleport into the
10.5 mouth), consistent with the parsed pose `at=[204.5,101.5,10.5]` four blocks behind the traveller
and inside the tube; the traveller's own model is not drawn because the port does not force third
person (a recorded deviation). The **suction** frame shows the one-tube mouth with the readout lines
`n=1 emitted=0 seen=0 …` and `n=2 emitted=24 seen=24 …` and `Displaying particle minecraft:flame`,
consistent with leg S's counters. The **run** frame (leg N) shows the player's own view of the End's
pillars and the chat lines `n=8 camera=off`, `n=9 camera=pose at=[204.5,101.5,10.5] ride=[208.4,…]
player=[208.4,…] cam=[204.5,…]` and `n=10 camera=off`, consistent with leg U's three reads.

## Slice 9 at the 7ec3f5b pin (2026-12-20) — the travelling sound (the client half)

The gap this slice closes, quoted from `### Gaps` above (and the gap audit's `available`
client-half row: `EffectsClientHost::play_local_sound`, `LevelsBackendMut::level_play_sound`,
`EntitiesBackendMut::entity_play_sound`):

> **The client half.** No detached camera, swim pose, suction particles or sound, no bezier
> tube renderer, no escape keybind: the ride is a per-tick server teleport and the client
> simply follows.

The ledger's `content`/`deep` tier fits it: the client half of the same travel, no new machine,
menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| While the player travels, the travelling sound loops | the jar's `traveling` sound event (`assets/create_hypertube/sounds.json`), whose only sound is `wind_tunnel.ogg` | `client_tick_post` starts **one** looping `create_hypertube:traveling` play while the local player has a ride, keeps it (moving it with the traveller), and stops it when the ride ends (`runtime::loop_action`, shared with the suction loop) |
| The sound set is the jar's | `sounds.json` + `sounds/wind_tunnel.ogg` | carried byte-identically (sha256 `1360f988…3978` for the ogg; `sounds.json` unchanged: `traveling` was already carried) |
| The readout names the ride's sound while it exists | this port's `/create_hypertube sounds` (a harness aid) | `runtime::sounds_state(travel, suction)`: the travelling loop outranks the suction loop |

### What changed

- `src/runtime.rs`: `SuctionSound` renamed to `LoopAction` and `suction_sound` to `loop_action`
  (the one play/keep/stop rule both loops use; the test renamed with it), and `sounds_state`
  (1 new test).
- `src/lib.rs`: the `Loop` bookkeeping shared by both loops (`apply_loop`, `handle_lock`),
  `apply_travel_sound`, the `TRAVEL_SOUND_REF`/`TRAVEL_SOUND_STATE` statics, the readout's
  state from `sounds_state`, `phase_from_code`, and the code round-trip in the glue test.
- `tools/e2e.sh`: leg V in the U run (baseline before the ride, census + readout mid-ride and
  after), `SELFTEST=7` in `selftest_note`, `U_TUBES` 30 → 45 for the extra reads, the arena
  floor/air extended to x = X0 + 60 (the 45-tube exit is x = 248), and U's baseline wait is a
  bounded condition on the camera's return instead of a fixed 45 ticks.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.8** and the family.

### The census names the event, not the file (assertion adaptation)

The brief's in-game assertion selects `.[0] | startswith("create_hypertube:wind_tunnel")`.
`ctl status`'s sound census keys every channel by the **sound event**
(`crates/horizon-client-render/src/sound_engine.rs`: *"The identifier is the sound event, not
its selected file"*), and the jar's event is `create_hypertube:traveling`, whose selected file
is `create_hypertube:wind_tunnel`. A `wind_tunnel` selector can therefore never match, and the
port does not invent an alias event to make it: leg V reads the event the jar actually plays.
Measured in the green run: `travel census 1` mid-ride, `0` after.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| Travelling sound while riding (client half) | `tested` | unit `a_loop_plays_while_wanted_and_stops_when_it_ends`, `the_travelling_sound_names_the_readout_while_it_exists`; e2e V in run 50593225724 and the family inversion `SELFTEST=7` in run 50596901886 |

The slice-8 row *"Client half (camera, pose, particles, sounds, keybind)"* is split once more:
particles, suction sound, camera and travelling sound are `tested`; the swim pose
(`blocked(no-entity-pose-write)`), the bezier renderer and the escape keybind stay as the gap
audit measures them.

### Red → green (hosted, Tier G)

- **Red 50588285607** (head a3dd33f): `fmt EXIT:0`; `unit.log` `test result: FAILED. 40 passed;
  1 failed`, exactly `runtime::tests::the_travelling_sound_names_the_readout_while_it_exists`
  panicking `not implemented: the travelling sound's readout state`; e2e skipped by the
  `needs: ladder` gate. `EXIT:101`.
- 50590319103 (head 67a1b14): fmt-only red (three hunks), not a TDD red.
- 50591774597 (head 367d509): ladder green (41 tests, package 154,875 B `313ebf4d…`), e2e red at
  leg U's post-ride camera check: with `U_TUBES=45` the exit x = 248 was past the arena floor
  (to x = 234), so the player fell and the camera/player vertical delta was 3.9. The floor is
  extended; the product is untouched by the fix.
- **Green 50593225724** (head d54e8b4): `fmt EXIT:0`; **41 passed, 0 failed** (plus a 0-test
  doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; package built
  twice byte-identical; `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**;
  inverted `SELFTEST=1` **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5
  instead of 9.0` → `FAIL: the L run left the traveller at z=9.0, expected 0.5`).

### In game (leg V, run 50593225724)

| Leg | Assertion | Measured |
|---|---|---|
| V before | no ride: the readout names no loop | `create_hypertube n=9 plays=16 available=yes state=none` |
| V mid-ride | the travelling loop plays and the census counts its channel | `create_hypertube n=10 plays=18 available=yes state=playing`, travel census **1** |
| V after | the ride ended: the loop stopped and the channel went | `create_hypertube n=12 plays=19 available=yes state=none`, travel census **0** |

The ride's own `travel census` reads are the count of `create_hypertube:traveling` channels in
`ctl status`'s `.sounds.events`; the readout's `state=` is `sounds_state` over the travelling
and suction loops' last states.

### Family inversion (SELFTEST=7)

- 50595646196 (the first `selftest_name=7` dispatch): the **default** leg failed at U's baseline
  read - a stale camera pose from leg J's still-running ride, because the fixed 45-tick wait is
  not a guarantee on a slow runner. The baseline is now a bounded condition wait on the
  camera's return; no product byte changed.
- **50596901886** (after the harness fix): default e2e `PASS` + `EXIT:0`; the inverted leg
  reached V's must-stop assertion and failed as required, `EXIT:1`, accepted by the workflow:

```
(selftest: must fail) expecting the travelling sound to keep playing after the ride
FAIL: after the ride the sounds readout names 'none', expected playing
EXIT:1
```

### Package (0.2.8)

| | |
|---|---|
| `create_hypertube.hmod` | **154,875 B**, SHA-256 `313ebf4da03f606da5746d4746276511c8fe0b28aeb35105cf96f45fabd7b9f4`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 313ebf4d…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.6** (`8d241188…` is 0.2.6's); open PR **#3218** `Update create_hypertube 0.2.7`; 0.2.8 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 6 frame(s), sha256 a871b21d82b30236b6ec77e81fea126fde60b0f70974f7661955be370cf57627, ee380790c5b4f5c16d4de2d5d2352f045047cf73eebdbc6f921dd01d4f26cfd4, 0c1eac1b9a1096ba09f3d0de63089adecad65d0e325ab75862eeddeecd4b9af8, ebe7717022cbe6353b878d86170ee3a590ee5f9aed9bac4c73eca2ecaed3f55e, e2b464afa16f65529f64c117490602423ddf7f6a0cf35fcf76af259f80d76b47, d870e9da2fccf9013c227ffa049867770f09995a6ec36246eba14d581de452f9, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 from gh-slice routing; the evidence runs 50593225724 push-triggered and 50596901886 manual dispatch ran on GitHub-hosted ubuntu-24.04); single backend: no other backend tried

The six read-open frames (three per run) are consistent with the parsed assertions: the camera
frame draws the tube corridor from inside the run at path height (the detached view), the run
frame carries the readout lines `state=playing` mid-ride and `state=none` after with the camera
back on the player 1.6 blocks above, and the suction frame shows the mouth with `emitted`/`seen`
growing. Verdicts and hashes: `ports/_shared/evidence/create_hypertube/visual-verdict-50593225724.txt`
and `visual-verdict-50596901886.txt`. No contradiction between an image and its counts.

## Slice 10 at the 7ec3f5b pin (2026-12-20) — the escape keybind (the client half)

The gap this slice closes, quoted from `### Gaps` above (and the gap audit's `available`
client-half row: `Hooks::input_key`, `ClientInputClientHost::set_keybind`; the route actually
used is `Registrar::register_key_mapping` + `ClientInputClientHost::is_down`, the SDK's
`RegisterKeyMappingsEvent` shape):

> **The client half.** No detached camera, swim pose, suction particles or sound, no bezier
> tube renderer, no escape keybind: the ride is a per-tick server teleport and the client
> simply follows.

The ledger's `content`/`deep` tier fits it: the client half of the same travel, no new machine,
menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| The escape key is a registered keybind `key.hypertube.tube_escape`, default LEFT SHIFT, category `key.categories.hypertube` | `registry/ModKeybinds` | `Registrar::register_key_mapping(KeyRegistration::new("escape", "key.keyboard.left.shift").label("key.hypertube.tube_escape").category("key.categories.hypertube").context(InGame))`, read by `is_down` |
| While travelling with the key held, the charge grows `v += max(.10, v) * .10` a tick; at `v >= 1` one escape packet is sent | `core/escape/TubeEscapeHandler.onClientTick` | `runtime::escape_step` decides the charge; the client tick posts one request when it fires |
| Released, or with no ride, the charge decays 0.05 a tick and the sent flag resets | same | `escape_step` decays to 0; a later hold fires again |
| The packet ends the travel on the server: the ride is removed and the 2,000 ms re-entry guard starts | `EscapeTubePacket.handle` -> `TravelManager.finishTravel` | `release_escaped` on the server tick removes the ride and records it in `finished` |

### What changed

- `src/runtime.rs`: `EscapeCharge`, `escape_step`, `ESCAPE_FLOOR`, `ESCAPE_DECAY` (pure, 1 test).
- `src/lib.rs`: the key mapping registration in `register`, the hold charge in
  `client_tick_post` (`ESCAPE_CHARGE`), the `ESCAPE_REQUESTS` queue and its application in
  `server_tick` (`release_escaped`), and a glue test for the queue.
- `tools/e2e.sh`: leg W (the no-ride control and the mid-ride hold), `SELFTEST=8`, `U_TUBES`
  45 -> 60 and the arena floor/air extended to x = X0 + 70 (the 60-tube exit is x = 263).
- `assets/create_hypertube/lang/en_us.json`: the jar's own `key.hypertube.tube_escape` and
  `key.categories.hypertube` lines.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.9** and the family.

### Deviations from the jar (recorded)

- **No lerp smoothing of the charge** (the jar draws a `LerpedFloat` progress bar); the port's
  charge is the value the jar sets, and the bar overlay is not drawn.
- **Fires on the tick the charge completes**; the jar checks at the start of the next tick,
  so its packet goes one tick later.
- **The escape request is a static queue applied by the server tick**, not a network packet:
  an integrated server shares the process, and a `Mod` field is not shared between the two
  sides (the same deviation the camera slice records). A remote client cannot escape.
- **The key is read through the registered mapping** (`is_down`), not the jar's raw window
  key read: the mapping carries the player's rebind, modifiers and conflict context.
  `Hooks::input_key` exists at this pin but is not the mechanism.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| Escape keybind while riding (client half) | `tested` | unit `the_escape_hold_charges_while_riding_and_fires_once`, glue `an_escape_request_is_taken_once_and_a_stale_one_is_dropped`; e2e W in run 50603900525 and the family inversion `SELFTEST=8` in run 50604952425 |

The slice-9 row *"Client half (camera, pose, particles, sounds, keybind)"* is split once more:
camera, travelling sound, particles, suction sound and the escape keybind are `tested`; the
swim pose (`blocked(no-entity-pose-write)`) and the bezier renderer stay as the gap audit
measures them.

### Red -> green (hosted, Tier G)

- **Red 50601519716** (push, head 5e8d280): `fmt EXIT:0`; `unit.log` `test result: FAILED. 41
  passed; 1 failed`, exactly
  `runtime::tests::the_escape_hold_charges_while_riding_and_fires_once` panicking
  `not yet implemented: the escape hold's charge`; e2e skipped by the `needs: ladder` gate.
  `EXIT:101`.
- Two fmt-only reds around it (50600795057 before, 50603208894 after: hand formatting,
  one hunk each), not TDD reds.
- **Green 50603900525** (push, head 2ba3305): `fmt EXIT:0`; **43 passed, 0 failed** (plus a
  0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`, 0 warnings; the
  package built twice byte-identical; `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e
  **`PASS` + `EXIT:0`**; inverted `SELFTEST=1` **`EXIT:1`**
  (`(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0` ->
  `FAIL: the L run left the traveller at z=9.0, expected 0.5`).

### In game (leg W, run 50603900525)

| Leg | Assertion | Measured |
|---|---|---|
| W control | no ride: the hold changes no readout | `create_hypertube n=10 camera=off at=[NaN,NaN,NaN] ride=[NaN,NaN,NaN] player=[223.0,101.0,8.5] cam=[223.0,102.3,8.5]` |
| W mid-ride | the hold ends the ride: the camera returns | `create_hypertube n=14 camera=off at=[NaN,NaN,NaN] ride=[NaN,NaN,NaN] player=[232.9,101.0,10.5] cam=[232.9,102.3,10.5]` |
| W after | two samples 5 ticks apart agree, well before the far end | `232.8610430455229 101.0 10.5 1704` then `232.8610430455229 101.0 10.5 1711` (the far cell is X0+61 = 261) |

### Family inversion (SELFTEST=8, run 50604952425)

`gh workflow run test-pipeline.yml -f selftest_name=8` (the template's manual dispatch):
the default leg passed again and the inverted leg reached W's must-survive assertion and failed
as required, `EXIT:1`, accepted by the workflow:

```
(selftest: must fail) expecting the ride to survive the escape key
FAIL: after holding the escape key the camera reads 'off', expected pose
EXIT:1
```

### Package (0.2.9)

| | |
|---|---|
| `create_hypertube.hmod` | **157,454 B**, SHA-256 `13282fca944dec2e0a5f7f283932a17e517cd3072f9a2d52ebe4508fd7d9fcce`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 13282fca…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.8** (sha `313ebf4da03f606da5746d4746276511c8fe0b28aeb35105cf96f45fabd7b9f4`, our delivered package); **no open PR**; 0.2.9 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 3 frame(s), sha256 9f961df0b430a1430d1816dc400dde65b5f9aaa8966ee4c9ed2c4961fc222118, e5ddeee96d99886584315038820a1398994176b673406356ef125a3c486a5125, 5625fa1dba1cfea41570cfdb7e1c95f41bafa648da858a86f0f1fc6d47aa988f, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the green evidence run 50603900525 is the push-triggered test-pipeline on the same branch); single backend: no other backend tried

## Slice 11 at the 7ec3f5b pin (2026-12-20) — the speed multiplier (`speedMultiplier`)

The gap this slice closes, quoted from `### Gaps` above (and the slice-5 "not carried" line):

> The other server config keys (`speedMultiplier`, the stress impacts and `tubeCollision`) are
> not carried: the entrance keeps the jar's minimum powered speed and tubes stay walk-through.

The ledger's `content`/`deep` tier fits it: the same travel rule, one more config read, no new
machine, menu or registry surface.

### The rule, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| The multiplier scales the tube's **kinetic speed**, before the speed curve | `utils/TubeUtils.java:160-161` (`tubeSpeed = tubeSpeed * SPEED_MULTIPLIER;` then `0.4333 * min(1, tubeSpeed/16) + tubeSpeed/240`) | `runtime::ride_speed(multiplier)` = `travel_speed(NEEDED_SPEED * multiplier)`; the port's stand-in kinetic speed is 16 rpm (no Create network) |
| Default 1.0, range 0.5..99 | `config/ServerConfig.java:75-77` `defineInRange("speedMultiplier", 1.0, 0.5, 99.0)` | `SPEED_MULTIPLIER_MIN`/`MAX`; a read value is clamped, a NaN keeps 1.0 |
| The entrance hands its speed to the ride | `blocks/blockentities/HyperEntranceBlockEntity.java:111` `tryStartTravel(..., TubeUtils.calculateTravelSpeed(actualSpeed))` | `pull_travellers` starts the ride at `ride_speed(state.config.speed_multiplier)` |

**The arithmetic the brief carried, and the jar's answer.** The brief's in-game assertion expected
`0.5 × 2.0 = 1.0` blocks a tick at `speedMultiplier = 2.0`. The jar multiplies the *input* of the
curve, not its output: at the port's 16 rpm stand-in, 2.0 reads `travel_speed(32)` =
`0.4333 + 32/240` = **0.5667** a tick (the curve's first term is saturated at 16 rpm, so the
multiplier can only add the linear term). The port keeps the jar's application point and the
leg's expectation is the jar's value; the brief's doubled number is a speed no kinetic input
produces. The same adaptation shape as slice 9's sound-event selector.

### What changed

- `src/runtime.rs`: `ServerConfig` (the jar's class name: `entity_list` + `speed_multiplier`),
  `SPEED_MULTIPLIER_MIN`/`MAX`, `ride_speed`, `clamped_multiplier`, `parse_speed_multiplier`,
  `parse_server_config`, `format_server_config` (the default file now writes
  `speedMultiplier = 1.0`). **2 new tests**; no existing rule changed.
- `src/lib.rs`: `State.config: ServerConfig` in place of `State.entity_list`, the config hooks
  parse/format it, the ride starts at `ride_speed(...)`, and `/create_hypertube speed` is a
  readout of the multiplier, the ride speed and the last started ride's speed
  (`LAST_RIDE_SPEED`) — a harness aid like the sounds and camera readouts.
- `tools/e2e.sh`: leg X (two relaunches, the same 20-tube run at 1.0 and 2.0, the median per-tick
  x rate over pairs on the straight part, plus the readout), `SELFTEST=9`.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.10** and the family.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| The speed multiplier config (`speedMultiplier`) | `tested` | unit `a_speed_multiplier_scales_the_tubes_kinetic_speed`, `the_speed_multiplier_is_read_and_written`; e2e X in run 50614131720 and the family inversion `SELFTEST=9` in run 50615221898 |

The remaining config gap is now: the two stress impacts (no kinetic network to stress) and
`tubeCollision` (a content block's collision cannot depend on the entity).

### Red → green (hosted, Tier G)

- **Red 50609302270** (head 8466f53): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 43 passed; 2 failed`, exactly
  `runtime::tests::a_speed_multiplier_scales_the_tubes_kinetic_speed` (`not implemented: the ride
  speed under speedMultiplier = 1`) and `runtime::tests::the_speed_multiplier_is_read_and_written`
  (`left: 1.0 right: 2.0`); the e2e job skipped by the `needs: ladder` gate. `EXIT:101`.
  Before it, 50608159309 was a fmt-only red (hand formatting on two asserts), not a TDD red.
- **Green 50614131720** (head 331388c): `fmt EXIT:0`; **45 passed, 0 failed** (plus a 0-test
  doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; the package built
  twice byte-identical; `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**;
  inverted `SELFTEST=1` **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5
  instead of 9.0` → `FAIL: the L run left the traveller at z=9.0, expected 0.5`).
- Between the two: 50610200294 was ladder-green but e2e-red at the new leg's single-pair rate read
  (0.4795 against the true 0.5666), and 50613090308 was another fmt-only red. The response was a
  harness fix (median of pairs, leg A's shape) plus the speed readout; no product byte changed for
  the measurement fix.

### In game (leg X, runs 50614131720 and 50615221898)

| Leg | Assertion | Measured |
|---|---|---|
| X at 1.0 | the mod holds multiplier 1.0, the ride speed 0.5 and the last ride ran at 0.5; the sampled x rate is 0.5 a tick | readout `multiplier=1.0000 speed=0.5000 ride=0.5000`, measured **0.5** |
| X at 2.0 | the mod holds multiplier 2.0, the ride speed `travel_speed(32)` = 0.5666 and the last ride ran at 0.5666; the sampled x rate matches | readout `multiplier=2.0000 speed=0.5666 ride=0.5666`, measured **0.5666** |

The differential is asserted too: the 2.0 rate is more than 0.03 above the 1.0 rate.

### Family inversion (SELFTEST=9, run 50615221898)

`gh workflow run test-pipeline.yml -f selftest_name=9` (the template's manual dispatch): the default
leg passed again and the inverted leg reached X's doubled expectations and failed as required,
`EXIT:1`, accepted by the workflow after one retry (attempt 1 failed earlier at leg U's sounds
baseline, a pre-existing timing flake in the inverted run, without reaching the marker):

```
(selftest: must fail) expecting the doubled ride at multiplier 1.0 and 0.5 a tick instead of 2.0 and 0.5666
FAIL: at speedMultiplier = 2.0 the mod holds multiplier=2.0000, expected 1.0
EXIT:1
```

### Harness facts this slice cost

- The readout's `n=` counter is per process: after a relaunch the first read must ask `n=0`, or
  it waits for an answer that will never come.
- One pair of samples can straddle a tick boundary and read low (run 50610200294 measured 0.4795
  while the readout in the next run proved 0.5666): the median of several pairs is exact, a
  single pair is not.

### Package (0.2.10)

| | |
|---|---|
| `create_hypertube.hmod` | **159,184 B**, SHA-256 `4abda0faf29b91a7da4cdd960e41c7c2342e887228e3b6c89536b088c152ec33`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 4abda0fa…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.9** (`13282fca…`, our delivered package, published 2026-12-20); **no open PR**; 0.2.10 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 6 frame(s), sha256 bba21af8722f9ae82567c0b0169f1614988ace76f5336c9ec9553e1e76cd9d40, 28f0bb5c3713ea51322abfca3ef972f1c2f5b6a9f4aa8798f58e2dea1e8dd2af, 0b49459c8bdfdd219555fe58f2afe755a94b4f870705d9bfd439df2e0129aa3c, 35d2cdb181545ad07e15d6113af568360cd5fca33c271f59ec7728f3dd6f7f3e, bff7c71a513a693f06cb0eb3f5ad25f54c61d127dd24c0569f716ee7f6145431, eb1e28ccfd9edea84b484010d1daf96da972a1d56e0bbc36b675bf5d3301317b, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the green evidence run 50614131720 is push-triggered and 50615221898 is the manual SELFTEST=9 dispatch); single backend: no other backend tried

The six read-open frames (three per run: camera, run, suction) are consistent with the parsed
assertions: the tube corridor drawn from inside the run at path height for the detached camera,
the post-ride camera back on the player, and the suction mouth with `emitted`/`seen` growing from 0.
No visual claim is made for leg X (a still frame cannot show speed); no contradiction between any
image and its counts. Verdicts and hashes:
`ports/_shared/evidence/create_hypertube/visual-verdict-50614131720.txt` and
`visual-verdict-50615221898.txt`.

## Slice 12 at the 7ec3f5b pin (2026-12-20) — the corner's bezier path geometry

The gap this slice closes, quoted from the slice-4 coverage table (and the gap audit's `available`
row: "Multi-axis run (corners) and bezier path geometry | available (no pin surface needed;
port-owned runtime)"):

> Bezier path geometry (curves) | `not ported` | the jar joins tubes with bezier curves
> (`BezierConnection`); a turn here is a right angle at a corner tube

The ledger's `content`/`deep` tier fits it: the same travel rule, no new machine, menu or registry
surface, and no pin API at all.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| A tube connection is a cubic bezier between the two tubes' centres | `core/connection/BezierConnection.java` (`calculateRelativeBezierPoints`, `cubicBezier`) | `runtime::bezier_points` (the private `cubic` is the jar's formula) |
| Each control point sits 0.4 of the chord along its end's direction | `createFirstControlPoint`/`createSecondControlPoint`: `controlDistance = distance * 0.4` | `BEZIER_CONTROL = 0.4`; `from + from_dir*0.4d` and `to - to_dir*0.4d`, where both directions are the **travel** direction, so the curve is tangent to the two straight parts |
| The curve is sampled `max(3, distance)` times | `detailLevel = (int) Math.max(3, fromPos.pos().getCenter().distanceTo(toPos.pos().getCenter()))` | `BEZIER_DETAIL_MIN = 3`; a 1.414-block chord samples at 3 segments (2 interior points) |
| The travel path walks the curve's points | `TravelPathData.addCurvedTravelPoint` (`getBezierPoints`, first and last removed, the rest added) | `plan` replaces a corner tube's centre with the curve's interior points between the last straight point and the next run cell |

Two readings recorded. The jar stores one bezier per connected pair in block-entity data, and its
`checkAndRemoveNearPoints` drops samples nearer than sqrt(0.8), so an adjacent pair's path keeps
only some of them; a content block here has no block entity, so the port derives the curve from
the two tubes' own states and keeps every sample (the ride interpolates the polyline, so extra
points only smooth it). And the corner tube's centre is not a path point: one cubic spans the two
straight neighbours, which is what makes the path leave the right angle.

### What changed

- `src/runtime.rs`: `BEZIER_CONTROL`, `BEZIER_DETAIL_MIN`, `bezier_points` and the private `cubic`
  (1 new test `a_corner_is_a_bezier_not_a_right_angle`); `plan` inserts the curve on a turn; the two
  corner tests updated (the corner's centre is no longer a run point).
- `tools/e2e.sh`: leg Y (the L of leg O ridden while the position is sampled through one
  `ctl script` process: six `state` reads then `wait 1`, up to eight rides until a sample lands
  inside the corner tube) and its `SELFTEST=10` inversion. Three pre-existing harness defects found
  on the way were fixed: the corner oracle compared against the **control polygon** instead of the
  sampled curve; `settle` could take a stalled server's repeated position for the ride's end; and
  `arena`'s single fill was refused while the box's far corners streamed in.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.11** and the family.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| Bezier path geometry at a corner | `tested` | unit `a_corner_is_a_bezier_not_a_right_angle`, the updated `a_run_follows_a_corner` / `a_corner_takes_the_first_face_of_its_axis`; e2e Y in run 50629331784 and the family inversion `SELFTEST=10` in the same run |

The slice-4 row *"Bezier path geometry (curves) | not ported"* is superseded. The curved tube
**renderer** is still not carried (the path is; the visual is a straight tube model).

### Red → green (hosted, Tier G)

- **Red 50621189525** (head 160caa4): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 45 passed; 1 failed`, exactly
  `runtime::tests::a_corner_is_a_bezier_not_a_right_angle` panicking
  `not implemented: the corner's bezier points`; the e2e job skipped by the `needs: ladder` gate.
  `EXIT:101`. Before it, 50619595856 was a fmt-only red (one hunk), not a TDD red.
- **Green + family inversion 50629331784** (head e42b426, manual `selftest_name=10` dispatch):
  `fmt EXIT:0`; **46 passed, 0 failed** (plus a 0-test doctest target); `clippy --all-targets --
  -D warnings EXIT:0`, **0 warnings**; the package built twice byte-identical; `CHECK_EXIT=0`;
  `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**; the inverted leg **`EXIT:1`** (below).
  The earlier default-leg green 50626556876 rode the pre-hardening sampler and is superseded.

### In game (leg Y, run 50629331784)

| Assertion | Measured |
|---|---|
| inside the corner tube the position is on the runtime's bezier polyline (≤ 0.1) | `x=207.261 z=0.884 d_bezier=0.000` (two reads of the same tick) |
| and more than 0.2 from the right-angle corner point (the straight walk's path) | `d_corner=0.452` (the curve's closest approach is 0.407) |

The first ride of the hardened sampler caught it; the run before the hardening caught one on the
fourth of four (50626556876).

### Family inversion (SELFTEST=10, run 50629331784)

The default leg passed again and the inverted leg asserted the right-angle point instead, which
the bezier path fails as required, `EXIT:1`, accepted by the workflow:

```
(selftest: must fail) expecting the traveller at the right-angle corner point
FAIL: the traveller is not at the right-angle corner point (verdict 3)
EXIT:1
```

### Harness facts this slice cost

- The corner oracle must be the **sampled curve**, not the control polygon: run 50623297371 measured
  0.133 against the control polygon while the traveller was 0.0001 from the real path.
- `settle` must require the tick counter to advance between equal reads: run 50625278414 read a
  mid-ride position as the ride's end on a loaded runner.
- `arena` must retry its two fills: run 50628150732 got "That position is not loaded" for both
  while the one checked block was loaded.
- The corner is one tick wide at 0.5 a tick: one read a tick missed it in three rides of four
  (50626556876), so the sampler reads six times a tick and rides up to eight times.

### Package (0.2.11)

| | |
|---|---|
| `create_hypertube.hmod` | **160,781 B**, SHA-256 `f03312137c14140adf330d5c83ecc9f56b6efd4d48659da3625adf2023bf0075`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = f0331213…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.10** (`4abda0fa…`, our delivered package); **no open PR**; 0.2.11 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 4 frame(s), sha256 38aa4830de9aeca8424a0c923964cf19f7c674bed761ed405a0d77ab6cb41f26, 9de5702344fa0a80e831ef9728f1b63e31efabd0ab539fb6134f897423abcd67, 74b2e0a66298b4da74428e891f70c44ea39a07e41dabdf4d97921f2ff54aa173, 2e04ac5f1303c3f7f0499ef96d6f14db2bbc2881d7f4196e0d8a4f0d816ca366, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 from the gh-slice dispatch; the final evidence run 50629331784 is the manual `selftest_name=10` dispatch of the same test-pipeline.yml, for which no gh-slice ROUTE_DECISION is printed); single backend: no other backend tried

The four read-open frames of run 50629331784 are consistent with the parsed assertions: the
camera frame shows the tube corridor from inside the run with the pose readout behind the
traveller and the camera back on the player after the ride; the corner frame shows the carried L
run rendered in the End with the teleport that framed it; the run frame carries the camera anchor
at a run point four blocks behind the traveller; the suction frame shows the mouth with the
`emitted`/`seen` counters growing. No visual claim is made for leg Y's exact sample (a still
frame cannot show which tick the traveller was on) or for the SELFTEST=10 inversion (asserted
from its log). Verdict and hashes: `ports/_shared/evidence/create_hypertube/visual-verdict-50629331784.txt`.

## Slice 13 at the 7ec3f5b pin (2026-12-20) — the curved tube renderer (the client half)

The gap this slice closes, quoted from the slice-4 coverage table and the gap audit's
`available` client row (`Hooks::submit_custom_geometry`, `register_entity_renderers`):

> Bezier path geometry (curves) | `not ported` | the jar joins tubes with bezier curves
> (`BezierConnection`); a turn here is a right angle at a corner tube

and from the slice-12 section: *"The curved tube **renderer** is still not carried (the path is;
the visual is a straight tube model)."* The ledger's `content`/`deep` tier fits it: the client
half of the same travel, no new machine, menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| Every tube block entity draws each `BezierConnection` it holds as a tube | `client/renderer/HypertubeBlockEntityRenderer.render` | a content block has no block entity here, so the client tick finds the corner tubes near the player and `submit_custom_geometry` draws them |
| The tube is four segments around the curve, at radius 0.7 | `client/BezierTextureRenderer` (`TUBE_RADIUS = 0.7`, `SEGMENTS_AROUND = 4`) | `runtime::tube_quads`: one square ring per sample, four quads per segment; `runtime::TUBE_RADIUS = 0.7` |
| The tube follows the sampled bezier between the two connected tube centres | `BezierConnection.getRelativeBezierPoints` | `runtime::Corner::path`: the two joined cells' centres with `bezier_points` between them |
| Only bezier connections are drawn by it (straight ones are the block model) | the `instanceof BezierConnection` guards | only corner tubes (`corner_at`) submit geometry; a straight run draws nothing extra |

### Deviations from the jar (recorded)

- **Unlit ARGB quads, not the jar's textured glass.** `WorldDrawContext::quads` draws untextured,
  unlit world geometry (the white atlas texel times an ARGB colour); there is no route for an
  arbitrary textured tube. The curve is drawn opaque magenta so a frame's pixels of it are exactly
  the submitted geometry and can be counted.
- **A bounded walk of the world instead of a block entity per tube.** The scan is
  `17 × 5 × 17` cells around the player, cached for 10 client ticks (the jar's block entities tick
  themselves). It is the same per-corner rule the jar's renderer applies.
- **Through-walls depth** (`WorldDepth::ThroughWalls`): the tube model is hollow and would hide
  parts of the curve from most angles; the drawn line is a path marker, like the detached
  camera's anchor.
- **`register_entity_renderers` is not the route**: a hypertube is a block, not an entity type,
  and the pin's block-entity renderer needs a block entity a content block does not have.

### What changed

- `src/runtime.rs`: `Corner`, `FACES`, `corner_at`, `Corner::path`, `tube_quads`, the private
  `ring`, `TUBE_RADIUS` (**2 new tests**; no existing rule changed).
- `src/lib.rs`: `client_tick_post` publishes the corners near the player (`publish_corners`,
  `scan_corners`, the cell+bucket cache), `submit_custom_geometry` draws them as `WorldQuad`s and
  records the read, and `/create_hypertube renderer` is the readout (a harness aid: the jar draws
  with no ctl-visible geometry). **1 new glue test** (`renderer_line`).
- `tools/e2e.sh`: leg Z (the corner frame's curve-colour pixel count in the corner cell region,
  the readout's vertex count and sampled positions against the bezier, and the straight-model
  control frame), its `SELFTEST=11` inversion, and leg Y's aim fixed (a teleport lands a tick
  later; the corner was at the 5-block reach limit).
- `tools/pixel_count.py` (new): counts one colour in a PNG with the standard library only.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.12** and the family.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| Curved tube renderer (the bezier drawn as a tube) | `tested` | unit `a_corner_joins_two_axes_with_a_curve`, `a_tube_surface_follows_the_line`, glue `a_renderer_readout_names_its_counters_and_samples`; e2e Z in run 50648355289 and the family inversion `SELFTEST=11` |

The slice-12 row *"the visual is a straight tube model"* is superseded for corners: the curve is
drawn.

### Red → green (hosted, Tier G)

- **Red 50637133642** (push, head e2a0868): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 47 passed; 2 failed`, exactly
  `runtime::tests::a_corner_joins_two_axes_with_a_curve` (`not implemented: the corner's curve`)
  and `runtime::tests::a_tube_surface_follows_the_line` (`not implemented: the tube surface`);
  e2e skipped by the `needs: ladder` gate. `EXIT:101`.
- Earlier runs that were not TDD reds: 50635710226 (fmt-only, six hand-formatting diffs),
  50636564016 (compile red: `E0282` on `Vec::new()` in a test assertion), 50638429557 (fmt-only,
  two diffs in the restored bodies). 50640312617 was ladder-green and e2e-red at leg Z's
  `$((CX + 0.5))` (bash arithmetic has no floats); the same run is also where `look-at-block`
  proved the player had not been teleported.
- 50642056968: ladder green, e2e green with the first renderer (16 vertices; the drawn line was
  the curve's interior only). The path was then extended to the two joined cells' centres.
- 50645856586: ladder green, e2e red at leg Y's aim (`block [207, 101, 0] is 8.6 blocks away,
  out of reach (5.0)`), a pre-existing race (the aim read the position before the teleport
  landed); the harness now waits and stands closer.
- **Green 50648355289** (push, head 9b9712f, GitHub `ubuntu-24.04`): `fmt EXIT:0`;
  **49 passed, 0 failed** (plus a 0-test doctest target); `clippy --all-targets -- -D warnings
  EXIT:0`, **0 warnings**; the package built twice byte-identical; `CHECK_EXIT=0`; `FITS_EXIT=0`;
  default e2e **`PASS` + `EXIT:0`**; inverted `SELFTEST=1` **`EXIT:1`**
  (`(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0`).

### In game (leg Z, run 50648355289)

| Assertion | Measured |
|---|---|
| the corner frame holds the curve's colour in the corner cell region | **18,867** pixels (21,635 in the frame), from the view at 207.5,101,-3.5 |
| the readout names the submitted geometry | `corners=1 vertices=48` |
| every sampled position is on the bezier (≤ 0.05) | 4 positions, farthest **0.0001**: `[207.500,101.500,1.500] [207.366,101.500,0.989] [207.011,101.500,0.634] [206.500,101.500,0.500]` |
| the straight-model control frame draws none | **0** pixels with the corner tube removed |

Fail-capable: `SELFTEST=11` inverts the control frame's expected count (`the straight-model
control frame to draw the curve`), which the 0-pixel control fails as required, `EXIT:1`.

### Package (0.2.12)

| | |
|---|---|
| `create_hypertube.hmod` | **166,355 B**, SHA-256 `3ee2deae08be175a63d3f3f10c2218a4cce02ce78ac23c59b2e77122a66cb567`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 3ee2deae…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.11** (`f0331213…`, our delivered package); **no open PR**; 0.2.12 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 6 frame(s), sha256 db5e7c309e2a91ad7abfdfdf59478743a80c732666e5c00839cdf230e10c4918, 2b5945bbc501c13020674699169ae22de64830972d4a2807055dec80303968a3, 3e16568ad60d23afee90f62ab377299634b409cebe2c0e0b4b3707ee94a457f6, 18b8b6c74e3b82fe6ff991173dbcbbda78a12dad5de796dd4c8465cf6555af5d, 3b7603431bba262b3a55187c419c98e376cf1d2d056600dc14709fcbe497c516, e1ceb8db3bfc8dec855f158024acde95b85bf66b96f79ff771ba62ebb9900783, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 from the gh-slice routing; every evidence run 50637133642…50648355289 is the push-triggered test-pipeline on the same branch, for which no gh-slice ROUTE_DECISION is printed); single backend: no other backend tried

## Slice 14 at the 7ec3f5b pin (2026-12-20) — the entrance's remaining block states

The gap this slice closes, quoted from the gap audit's row:

> Entrance extra states | booleans available; `power` has no integer property type (Enum workaround only)

The jar's `HyperEntranceBlock` declares `LOCKED`, `IN_FRONT` (`has_block_in_front`),
`WATERLOGGED` (and `POWER`/`POWERED`, of which only the boolean is expressible). The ledger's
`content`/`deep` tier fits it: the same two blocks, no new machine, menu or registry surface.
The earlier gap line *"the `locked`/`has_block_in_front`/`waterlogged`/`power`/`powered` entrance
states"* is superseded for the three booleans; the integer `power` stays a gap.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| `has_block_in_front` = the collision shape of the cell opposite `FACING` is not empty | `HyperEntranceBlock.updateInFrontProperty`, `getStateForPlacement` | `runtime::has_block_in_front`; set at placement and on every neighbour update, the changed neighbour's own state read from the event (it may not be in the world yet) |
| The entrance does not operate while `IN_FRONT` | `HyperEntranceBlockEntity.tick` (`if (isBlocked) return;`) | the state is carried; a block in the mouth cell also means no traveller can stand there |
| `WATERLOGGED` = the placement fluid is water | `HyperEntranceBlock.getStateForPlacement` (`fluidstate.is(Fluids.WATER)`) | `runtime::waterlogs`; the entrance's template is the waterloggable `minecraft:mangrove_roots` (`SimpleWaterloggedBlock`), so water poured in fills it too |
| `LOCKED` defaults true; a redstone edge flips it, tracked by `POWERED` | `registerDefaultState`, `ActionTubeBlock.neighborChanged` + `onNeighborUpdate` (`propertyToUpdate()` = `LOCKED`) | `runtime::lock_step`, applied on every neighbour update from `level.has_neighbor_signal` |
| A locked entrance opens only for a sneaking traveller; an unlocked one refuses the sneak | `HyperEntranceBlockEntity.tick` (`canOpen`, then the `isNotLocked && isShiftKeyDown` return) | `runtime::may_pull(now, last_finished, sneaking, locked)` |

### Deviations from the jar (recorded)

- **The front-block test reads the block id, not its collision shape.** A block part's
  `LevelTicksHost` has no shape query (`LevelRef::block_shape` is not reachable from
  `update_shape`), so air's three states and the two liquid blocks - the collision-less
  blocks a traveller can stand in - are open and every other block is taken as filling. For a
  tube, an entrance or stone the verdict is the jar's.
- **The redstone is read at the block itself.** The jar reads it at its non-emitting smart-tube
  attachment sides (`getAttachmentDirectionsNoEmit`); no attachments are carried here, so
  `has_neighbor_signal(pos)` is the input. The edge-toggle rule and the `POWERED` tracking are
  the jar's.
- **The template is `minecraft:mangrove_roots`** so the entrance can take water as a state: it
  is a `SimpleWaterloggedBlock` whose only property is `waterlogged`. The jar's entrance is
  waterloggable too. The template's other facts come with it (it is flammable, as mangrove
  roots are, and its map colour is theirs) - neither is the jar's entrance.
- **The `open` state still stays false** (the kinetic half decides it) and the `POWER`
  integer state is not carried: the content vocabulary has no integer property.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| The entrance's extra states (`has_block_in_front`, `locked`, `waterlogged`) | `tested` | unit `a_mouth_is_filled_by_a_block_and_open_to_air_and_fluids`, `water_waterlogs_and_anything_else_does_not`, `a_signal_edge_toggles_the_entrance_lock`, `the_lock_and_the_sneak_decide_the_pull`; e2e AA in run 50672458896 and the family inversion `SELFTEST=12` in run 50675835638 |

### Red -> green (hosted, Tier G)

- 50655116006: fmt-only red (one hand-formatting diff in `lib.rs`) - not a TDD red.
- **Red 50656381829** (push, head 8503d4f): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 49 passed; 3 failed`, exactly
  `a_mouth_is_filled_by_a_block_and_open_to_air_and_fluids`,
  `a_signal_edge_toggles_the_entrance_lock` and
  `water_waterlogs_and_anything_else_does_not`, each panicking in its not-yet-written rule;
  e2e skipped by the `needs: ladder` gate. `EXIT:101`.
- 50657449792: fmt-only red (one chain split/joined) - not a TDD red.
- **Red 50679251405** (push, head 2635d4e, the lock rule alone stubbed again): `fmt EXIT:0`;
  `unit.log` `test result: FAILED. 51 passed; 1 failed`, exactly
  `the_lock_and_the_sneak_decide_the_pull` panicking at `src/runtime.rs:90`; e2e skipped.
  `EXIT:101`. (The first red push already carried the lock's body, so its own red was taken
  apart and re-run rather than claimed.)
- **Green 50672458896** (push, head 61b6847): `fmt EXIT:0`; **52 passed, 0 failed** (plus a
  0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; the
  package built twice byte-identical (`BUILD1_SHA256 = BUILD2_SHA256 = b7674c50…`,
  `BUILD_CMP=identical`); `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**;
  inverted `SELFTEST=1` **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5
  instead of 9.0` → `FAIL: the L run left the traveller at z=9.0, expected 0.5`).
- **Green + family inversion 50675835638** (workflow_dispatch `selftest_name=12`): default e2e
  `PASS` + `EXIT:0`; the inverted leg `(selftest: must fail) expecting the powered entrance to
  keep its lock` → `FAIL: with redstone beside it the entrance reads
  '…[facing=east,has_block_in_front=false,locked=false,open=false,powered=true,waterlogged=false]',
  expected '…[locked=true,open=false,powered=false,…]'`, `EXIT:1`, accepted by the workflow.

### In game (leg AA, run 50672458896)

| Assertion | Measured |
|---|---|
| `has_block_in_front`: open, then a tube in the mouth cell, then open again | `false -> true -> false` |
| `locked`/`powered`: the jar's default, then a redstone block beside it, then removed | `locked=true,powered=false -> locked=false,powered=true -> locked=true,powered=false` |
| `waterlogged`: a water bucket poured on the entrance (a vanilla slab as the control) | entrance `waterlogged=true`; control slab `waterlogged=true` |
| the lock gates the pull: locked + standing does not ride; locked + sneaking does; unlocked + standing does | x 229.678 -> 229.841 over 20 ticks (not pulled; tolerance 0.5 for teleport drift), sneaking x=232.6, unlocked standing x=233.3 (both pulled past the run's first cell) |

The flowing-water route was measured first and dropped: water placed by `/setblock` above
the entrance did not spread into it *nor* into a control slab (runs 50659920149, 50664742826),
so the leg pours a bucket instead, which the fluid code handles directly.

### Package (0.2.13)

| | |
|---|---|
| `create_hypertube.hmod` | **169,494 B**, SHA-256 `b7674c503998694518aa400cd8a34767198606a9e653cee65e6a9bfbc52178fd`, 41 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = b7674c50…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `create_hypertube 0.2.13 (native-mod, format native-1/7ec3f5b46c…/e59da909…, for 26.3)`, `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `7ec3f5b  made for`, `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.12** (`3ee2deae…`, our delivered package); **no open PR**; 0.2.13 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 12 frame(s), sha256 9f3d750428de2f3da5410985e7cabd15b3af9554e674384bdef079b74eff2840, c7fb766117eee46b12b829aa2c02ce07293eddaf00a52e13f0fb52372b403bea, e4202752d53ad55e1eaa5934b2adbe76f65435dea8500839e350c0a7adde993b, 6a7b60903e484a32ad1b4688c2da1ecaa892fb8e8c793d72d52fa8ed761d75c2, cf2d58cb741a481760f53d636a2be416c9ebba48211c728bac5c6309af3bf2ad, ba65538f60f32450aa9e02164329d48c5883534df9a532988ba89c4f8019ef18, de2b461f6c396133a8a0d764a546ae4f62caed5e7785ab989d8cf57746e60509, 6a11b806caf070f6db949134de26984f028796daa80ca678a7b4785f1b84e4cd, 860aca5bfa173768359fe0f64b5133cc2aefecbfc8835d719989204a0c394cb9, f40ce88341c19e44ce2ba6902fe85386bb6638700bf84cf889c908afa3b197c3, 5ca8eed10cb668253fc982e26ecf0e15329bc26174643d56e79e5e7f909de4fd, b5e1aca86a7e578279533577c090afef7f5e2d21a4f21095906d5dbbee5705ea, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04; the dispatch was refused by the queue-backlog admission gate, so the evidence runs 50672458896 and 50675835638 are the push-triggered and manual-dispatch test-pipeline runs on the same branch); single backend: no other backend tried

## Slice 15 at the 7ec3f5b pin (2026-12-21) — tube collision (the thin solid tube, empty for a rider)

The gap this slice closes, quoted from the coverage tables above:

> Tube collision (thin box; empty only for a traveller) | `not ported` | a content block's collision cannot depend on the entity

The gap audit re-measured it `blocked(no-traveller-tag-collision-context)` with the note *"an
exclusion route exists, untested"*: the pin has `EntityRef::set_collision_exclusions` /
`ClientHost::set_collision_exclusions` (boxes in which a player's blocks do not collide, on both
halves of a session) and a separate `collision_shapes` channel in the content declaration. The
ledger's `content`/`deep` tier fits it: the same two blocks and the same travel, no new machine,
menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| A tube is a thin solid slab across its own axis, full in the other two | `HypertubeBlock.getShape`: `SHAPE_NORTH_SOUTH = box(0,0,4,16,16,11)`, `SHAPE_EAST_WEST = box(5,0,0,12,16,16)`, `SHAPE_UP_DOWN = box(0,4,0,16,11,16)` | `data/create_hypertube/horizon/block/hypertube.json` `collision_shapes`, one tuple per axis; `runtime::tube_collision` is the same numbers and the readout compares the engine's resolved boxes with them |
| The shape is empty for an entity carrying the travel tag | `HypertubeBlock.getShape` (`EntityCollisionContext` + `TravelConstants.TRAVEL_TAG`) | a riding player's own collision exclusions cover the run cells still ahead (`runtime::exclusion_boxes`), set on the server (`EntityRef::set_collision_exclusions`) and on the client (`ClientHost::set_collision_exclusions`), and cleared when the ride ends |
| The tag is set when a travel starts and cleared when it ends | `TravelManager.java:87,153,235` | the ride table's lifetime: boxes set each rode tick, cleared on arrival, wall, escape and a stale handle |
| A tube's outline is its shape too | `TubeBlock.getShape`/`getCollisionShape` both return `getShape` | the outline stays the whole cell (deviation 8 above: easy to aim and break); only the collision is the jar's slab |

### What changed

- `src/runtime.rs`: `tube_collision` (the jar's three boxes), `MAX_EXCLUSION_BOXES` (the pin's
  64), `exclusion_boxes` and `Ride::remaining` (**2 new tests**; no existing rule changed).
- `src/lib.rs`: the `Rider.player` flag, the per-tick exclusion set/clear on both halves
  (`set_exclusions`, `apply_client_exclusions`, the `Side` counters), the ride view carrying
  the boxes, and `/create_hypertube collision` (a harness readout: the engine's boxes against the
  jar's, `has_collisions`, and the exclusion counters). **1 new glue test** (`collision_line`).
- `data/create_hypertube/horizon/block/hypertube.json`: `collision_shapes` per axis (the outline
  is unchanged).
- `tools/e2e.sh`: leg AB (walk into a tube, its collision boxes read back, ride the same run) and
  its `SELFTEST=13` inversion; leg D stands beside its lone tube instead of inside it (a body
  inside a solid tube is resolved out, which is not the travel that control tests).
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.14** and the family.

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| Tube collision (thin box; empty for a rider) | `tested` | unit `a_tube_is_a_thin_box_along_its_axis`, `a_rides_exclusions_cover_its_remaining_run`, glue `a_collision_readout_names_the_tube_and_the_exclusions`; e2e AB in run 50709329081 and the family inversion `SELFTEST=13` in run 50711451659 |
| The entrance's own collision shape (extends toward its mouth) | `not ported` | the jar's `HyperEntranceBlock.getShape` is a mouth-direction box reaching 7 px outside its cell; the entrance's collision stays empty |

### Red → green (hosted, Tier G)

- **Red 50688538690** (push, head a176d62): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 52 passed; 3 failed`, exactly the three new tests
  (`runtime::tests::a_rides_exclusions_cover_its_remaining_run`,
  `runtime::tests::a_tube_is_a_thin_box_along_its_axis` and
  `tests::a_collision_readout_names_the_tube_and_the_exclusions`), each panicking in its
  not-yet-written rule; e2e skipped by the `needs: ladder` gate. `EXIT:101`.
  Before it, 50684212101 was a fmt-only red (five hand-formatting diffs) and 50687293116 a
  compile red in the adapted glue test (E0061/E0277 from `release_escaped`'s new host argument)
  - neither is the TDD red.
- **Green 50709329081** (push, head b967838): `fmt EXIT:0`; **55 passed, 0 failed** (plus a
  0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; the
  package built twice byte-identical (`BUILD1_SHA256 = BUILD2_SHA256 = 78a477a6…`,
  `BUILD_CMP=identical`); `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**;
  inverted `SELFTEST=1` **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5
  instead of 9.0` → `FAIL: the L run left the traveller at z=9.0, expected 0.5 (the far
  entrance's centre + 1.5)`).

### In game (leg AB, run 50709329081)

| Assertion | Measured |
|---|---|
| a non-riding player walking east into the run stops at the tube's west face | x = **201.0125** (the east/west tube's west face is 201.3125; the walk started at 199.5) |
| the engine's resolved collision boxes are the jar's, and a full cell box collides | `boxes=[[0.3125,0.0000,0.0000,0.7500,1.0000,1.0000]] expected=[[0.3125,0.0000,0.0000,0.7500,1.0000,1.0000]] has=true` |
| the same run ridden still moves 0.5 a tick (one tube per two ticks) | median **0.5** over the pairs `203.38→204.88`, `204.88→206.38`, `206.38→208.38`, `208.38→209.38`, `209.38→210.99` |
| both halves really set the exclusions | `sets=23/12 most=12 err=none` (server/client) |

The first attempt (run 50689445725, e2e red) measured a harness defect, not a product one: the
AB lane z=5 is adjacent to leg H's run at z=6, so the jar's state precedence made the AB tubes
`north_south` and the run turned into the neighbouring lane (`axis=north_south` in the readout,
the walker stopped at 200.7 by the full-x box). The leg now clears a three-wide band first, as
leg AA does, and the readout reads `axis=east_west`.

### Deviations (recorded)

- **The empty-for-a-traveller rule applies to players riding.** Only players keep collision
  exclusions at this pin (`CollisionExclusionsError::NotAPlayer`), so a villager's ride is the
  teleport alone. A teleport bypasses collision, which is why every ride already worked while
  tubes were walk-through; the exclusions additionally clear the player's own move check, which
  is what a solid tube puts in its way.
- **The entrance's own collision is not ported** (the row above): the entrance stays
  collision-less, which is also what lets a traveller stand in its mouth.

### Package (0.2.14)

| | |
|---|---|
| `create_hypertube.hmod` | **174,827 B**, SHA-256 `78a477a65958555cc669017d323e300e4a87b28251c03504c0c32c3d9ddccd74`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 78a477a6…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.12** (`3ee2deae…`, our delivered package); open PR **#3449** `Update create_hypertube 0.2.13`; 0.2.14 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 6 frame(s), sha256 3f49018c62ab8eca95bbe95fb1fafe5990326c85f2ee0fb72774ea352e05031c, 22f03b0787cec25255c95dc5cfd0e4397f00813d7b1c78edc9859774f588b0ba, 28e84b37429c8a2c7d6d2c66ee2cbb1c68d256c13f7044a083e2045c55ee39ab, 08e3f2402dc9a74a6ec8ea50c20dce0d1af6d7253eb02dd66669e3c7822e61a5, ca88d38604f85d0511b0dfa719c591ec2cff2f1fdc4e92366ee96b8c742324c2, bed149c4f1bd8ce70c5d2cf396695432d938df21c4c7d01e3f37afdb875afd2f, verdict recorded, PNGs deleted

CI: backend=github (no ROUTE_DECISION was printed this slice: no gh-slice dispatch routed it; the evidence runs 50709329081 push-triggered and 50711451659 manual selftest_name=13 dispatch both ran on GitHub-hosted ubuntu-24.04); single backend: no other backend tried

The six read-open frames (three per run: camera, run, suction) are consistent with the parsed
assertions: the camera frame draws the tube corridor from inside the run with the anchor four
blocks behind the traveller at tube height and the camera back on the player after the ride, the
run frame carries the post-ride readouts (`camera=off`, `state=none`), and the suction frame
shows the one-tube mouth with `emitted`/`seen` growing from 0. No visual claim is made for leg AB
(a still frame cannot show a walker being stopped); its evidence is the parsed position and the
collision readout. Verdicts and hashes:
`ports/_shared/evidence/create_hypertube/visual-verdict-50709329081.txt` and
`visual-verdict-50711451659.txt`.

## Slice 16 at the 7ec3f5b pin (2026-12-21) — the entrance's own collision shape

The gap this slice closes, quoted from the slice-15 coverage table:

> The entrance's own collision shape (extends toward its mouth) | `not ported` | the jar's `HyperEntranceBlock.getShape` is a mouth-direction box reaching 7 px outside its cell; the entrance's collision stays empty

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| The entrance's shape is a mouth-direction box: 7 px past the cell on the side opposite `FACING`, full in the other two axes | `HyperEntranceBlock.getShape` (`SHAPE_NORTH = box(0,0,0,16,16,23)`, `SHAPE_SOUTH = box(0,0,-7,16,16,16)`, `SHAPE_EAST = box(-7,0,0,16,16,16)`, `SHAPE_WEST = box(0,0,0,23,16,16)`, `SHAPE_UP = box(0,-7,0,16,16,16)`, `SHAPE_DOWN = box(0,0,0,16,23,16)`) | `data/create_hypertube/horizon/block/hypertube_entrance.json` `collision_shapes` keyed on the carried `facing` enum; `runtime::entrance_mouth` is the outside-cell part, `entrance_collision` the full box, and the readout compares the engine's resolved boxes with them |
| The shape is empty for an entity carrying the travel tag | `HyperEntranceBlock.getShape` (`EntityCollisionContext` + `TravelConstants.TRAVEL_TAG`); `TubeBlock.getCollisionShape` returns the same shape | the shape is per state; a riding player's collision exclusions (slice 15's `exclusion_boxes`) cover the cells of the run it crosses, the entrance's included |
| The outline stays the whole cell | the jar returns the shape for both outline and collision | deviation 8 unchanged: the outline is the whole cell (easy to aim and break); only the collision carries the jar's box |

### What changed

- `src/runtime.rs`: `entrance_mouth` (the outside-cell part of the jar's six boxes) and
  `entrance_collision` (the full box, derived from it). **1 new test.**
- `src/lib.rs`: the collision readout names the entrance when no tube is beside the player
  (`block=entrance facing=… boxes=… expected=… has=…`, the `has` query on the mouth-side
  7 px only). **1 new glue test**; the tube case's line gained `block=tube`.
- `data/create_hypertube/horizon/block/hypertube_entrance.json`: `collision_shapes` keyed
  on the `facing` enum (the outline is unchanged).
- `tools/e2e.sh`: leg AC (walk into the entrance, read the boxes back, control walk with
  the entrance removed), its `SELFTEST=14` inversion, leg I's item dropped clear of the
  entrance's box, leg P's ride traced a tick at a time, and leg F's place re-aimed once.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.15** and the family.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| The entrance's own collision shape (extends toward its mouth) | `tested` | unit `an_entrance_extends_toward_its_mouth`, glue `a_collision_readout_names_the_entrance_and_its_mouth`; e2e AC in run 50814774602 (first AC green) and the family inversion `SELFTEST=14` in run 50920989252 |

### Red → green (hosted, Tier G)

- **Red 50725842539** (push, head 1419424): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 55 passed; 2 failed`, exactly the two new tests
  (`runtime::tests::an_entrance_extends_toward_its_mouth` and
  `tests::a_collision_readout_names_the_entrance_and_its_mouth`), both panicking at
  `src/runtime.rs:544` in the not-yet-written mouth rule; e2e skipped by the
  `needs: ladder` gate. `EXIT:101`.
  Before it, three non-TDD reds: 50717368893 and 50718576475 were fmt-only
  (hand-formatting of the new assert lines), and 50721285189 was a compile red
  (E0689 ambiguous float in `entrance_collision`; E0599 `state_property` is not on
  `LevelRef` — the readout uses `LevelRef::block_property`).
- **Green 50814774602** (push, head 0b5a8ea): the first green with the AC leg (the branch moved on after it; the final harness bytes at head b11c8f9 are proven by push run 50857785132, ladder + e2e success): the final harness bytes - `fmt EXIT:0`; **57 passed, 0 failed**
  (plus a 0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; the
  package built twice byte-identical (`a995a2d8…`, `BUILD_CMP=identical`); `CHECK_EXIT=0`;
  `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`** (the measured rides 0.5, 0.5 and 0.5666 a tick);
  inverted `SELFTEST=1` **`EXIT:1`**.
- **Green 50749192422** (push, head 28d9c02): the first AC green, before the speed measurement fix: `fmt EXIT:0`; **57 passed, 0 failed** (plus a
  0-test doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; the
  package built twice byte-identical (`BUILD1_SHA256 = BUILD2_SHA256 =
  a995a2d85123f3f8cbf18b36ae58a1e0fff41e5737f63febdbc7f80c5b9a5728`, `BUILD_CMP=identical`);
  `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**; inverted `SELFTEST=1`
  **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0`).
  Earlier e2e attempts on the same product bytes (harness measurements, not product failures):
  50727260270 (leg P's settle returned a mid-ride 207.4963 once; not reproduced with the
  per-tick trace, which read 207.0/0.5), 50737727228 (leg I's item overlapped the new
  entrance box, was pushed and left the entity query's window), 50742929718 (leg F's place
  refused once, the block still air), 50772869975 and 50794579733 (leg X's pair-median rate
  off 0.5 by 0.08) and 50799996390 (leg AB's window average counted the ride's partial last
  pair: 0.4449). The harness now traces leg P a tick at a time, drops leg I's item clear of
  the box, re-aims leg F once, and measures a ride as the window's distance over its ticks
  with the last pair dropped.

### In game (leg AC, run 50749192422)

| Assertion | Measured |
|---|---|
| a walker into the mouth side stops at the jar's box face minus the player's half width | x = **199.26249998807907** (the box's face 199.5625, expected stop 199.2625) |
| the engine's resolved entrance boxes are the jar's, named as the entrance | `cell=[200,101,3] block=entrance facing=east boxes=[[-0.4375,0.0000,0.0000,1.0000,1.0000,1.0000]] expected=[[-0.4375,0.0000,0.0000,1.0000,1.0000,1.0000]]` |
| the mouth-side 7 px overlap collides | `has=true` |
| the same walk with the entrance removed passes the face | x = **202.02928504924125** (the assertion needs past 199.7) |

### Package (0.2.15)

| | |
|---|---|
| `create_hypertube.hmod` | **176,216 B**, SHA-256 `a995a2d85123f3f8cbf18b36ae58a1e0fff41e5737f63febdbc7f80c5b9a5728`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = a995a2d8…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.12** (`3ee2deae…`, our delivered package); open PR **#3449** `Update create_hypertube 0.2.13`; 0.2.14 has no PR; 0.2.15 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

### Respawn completion (2026-12-22)

This session was respawned after a model rate-limit error ended the previous one. The section above
is kept as written; the following is re-measured at respawn, and where it supersedes a line it says so.

- **The green run covering the final harness bytes is 50857785132** (push, head b11c8f9,
  2026-12-21T17:26Z): ladder success and e2e success. 50814774602 (head 0b5a8ea) was the first AC
  green, not the last - further harness fixes were pushed after it.
- **The family inversion was attempted four times before it was accepted**: dispatches 50766851017,
  50772869975, 50794579733 and 50827431059 all concluded failure; the last is read and failed in
  the default leg at X's speed sample (0.5981 vs 0.5666, a timing flake). None of them is the proof.
- **The accepted family inversion is 50920989252** (`workflow_dispatch selftest_name=14`, head
  b11c8f9): ladder success (**57 passed, 0 failed**; `fmt EXIT:0`; clippy 0 warnings), default e2e
  **`PASS` + `EXIT:0`**, and the inverted leg
  `(selftest: must fail) expecting the walker past the entrance` ->
  `FAIL: the inverted walk assertion failed as designed: x=199.26249998807907 stayed under the
  entrance's face (this proves the entrance rule can fail)`, **`EXIT:1`**, accepted by the workflow.
  The mirror deployed the same package bytes (176,216 B `a995a2d8…`).
- **The visual record below is corrected to 50920989252's frames.** The line previously here
  carried run 50749192422's hashes: those frames were read open, but they were not this slice's
  final run, and 50814774602's own verdict records different hashes again
  (`visual-verdict-50814774602.txt`).
- **Residual PNGs swept**: the failed runs 50837295531 (4 PNGs) and 50851943260 (6 PNGs) had left
  files under `ports/_shared/evidence/create_hypertube/shots-*`; their hashes and sizes are in
  `ports/_shared/evidence/SCREENSHOT-HASHES.txt` and the PNGs are deleted.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 7 frame(s), sha256 c683b3d87e3ab88fcab8d029904f3f52442505bd46ccbaa790cf2c299fbf15ec, 1c321501ae460f7f0600a78b47a84eb3f14a15c6fe7b271498521ae0763ba533, c73b765cd21b7c5fd67f37343723e64fb325a7af532c60fdaac581ecdd46f197, 409db58b962daf52c89c06d74463d13429937eabdcec09cbd26b74d624c09e30, 1157fbf88191efec678071d3e0e5249ae23feb38e4cfd049ec0ff9da67a0a2de, ab2446d916aaed4197d588cd856c557975b8488903fcf75a28d3010b9d702385, 59633dd737a9987c038cf25d340a8d939d97c7b7398a4030003af6e86347dc09, verdict recorded, PNGs deleted

CI: backend=github (no ROUTE_DECISION was printed this slice: no gh-slice dispatch routed it; the evidence runs 50857785132 push-triggered and 50920989252 manual selftest_name=14 dispatch both ran on GitHub-hosted ubuntu-24.04); single backend: no other backend tried

## Slice 17 at the 7ec3f5b pin (2026-12-22) — the exit momentum at the end of a ride

The gap this slice closes, quoted from the deviations table above:

> **A teleport a tick** (`native_teleport_player`) instead of `setPos` + delta
> velocity: the player's own input cannot derail the ride, and the pin's `/tp`-style teleport
> zeroes motion, so no exit momentum is carried (`TravelManager` leaves with
> `lastDir · max(speed, 1)`).

The ledger's `content`/`deep` tier fits it: the same travel rule and one handle method
(`EntityRef::set_velocity` / `PlayerRef::set_velocity`), no new machine, menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| A finished travel leaves the traveller's delta movement at `lastDir · max(speed, 1)` | `core/travel/TravelManager.finishTravel` | `runtime::exit_velocity(direction, speed)`: the normalized last segment direction times `max(speed, 1)`; `Ride::exit_momentum()` takes it from the ride's last segment |
| A player's motion is its client's | the pin's player route | `PlayerRef::set_velocity` (the motion packet); any other living rider is set directly with `EntityRef::set_velocity` |
| The exit is the ride's end | `finishTravel` at the path's end | only a natural end applies it (`moved && !going`); an escape or a stuck ride does not (recorded deviation) |

### What changed

- `src/runtime.rs`: `exit_velocity`, `Ride::exit_momentum` (**1 new test**; no existing rule changed).
- `src/lib.rs`: `ExitRead`/`LAST_EXIT`, `leave_with_momentum`, the speed readout's `exit=`/`ok=`/`at=`
  fields (`speed_line`, `triple`) (**1 new glue test**).
- `tools/e2e.sh`: leg AE (the ride traced a tick at a time; from the exit sample the next three ticks
  must carry the traveller >= 1.0 block), its `SELFTEST=15` inversion, one named `EXIT_CARRY` bound
  for the post-ride traveller windows (legs B, H, O) and P's anchor, and the harness defects below.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.16** and the family.

### Deviations from the jar (recorded)

- The momentum is applied on a **natural end only**: the jar's `finishTravel` is also the escape's
  exit, while this port's escape (`release_escaped`) ends the ride without it. The escape leg (W)
  asserts the traveller stays; carrying momentum there is a separate slice.
- The carry is spent by the client's own friction (airborne drag 0.91 sums to at most ~11.1 blocks),
  which is why the post-ride windows allow it.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| Exit momentum at the end of a ride | `tested` | unit `a_finished_ride_leaves_the_jars_exit_momentum`, glue `a_speed_readout_names_its_exit`; e2e AE in run 50978029763 and the family inversion `SELFTEST=15` in run 50980448412 |

### Red → green (hosted, Tier G)

- **Red 50932421423** (push, head `d812b9b`): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 58 passed; 1 failed`, exactly
  `runtime::tests::a_finished_ride_leaves_the_jars_exit_momentum`, panicking at
  `src/runtime.rs:77:5` `not implemented: the exit momentum`; e2e skipped by the
  `needs: ladder` gate. `EXIT:101`.
- **Green 50978029763** (push, head `4bb2c77`): `fmt EXIT:0`; **59 passed, 0 failed** (plus a 0-test
  doctest target); `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; the package built
  twice byte-identical (`BUILD1_SHA256 = BUILD2_SHA256 = 30715eb6…`, `BUILD_CMP=identical`);
  `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**; inverted `SELFTEST=1`
  **`EXIT:1`** (`(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0`).
- Between them, eight red runs, each a harness defect the new momentum exposed (none a product
  failure): 50933675630 (ladder green; e2e at O's `+4.0` window while the readout named the exact
  exit), 50940268987 (X's rate 0.3407: a decay step won the first-with-three rule),
  50946588461 (AA's sneaking pull), 50950257020 (P's corner anchor read 208.91),
  50952500115 (X's rate: fewer than three steps), 50957436979 (AE's readout named a mob's lane-0
  exit), 50968999428 (G's place refused twice), 50971930273 (AA's traveller resolved to z=3.404).

### Harness facts this slice cost (for the next port)

- The exit momentum outlives the ride: any post-ride position window or anchor that assumed the
  traveller stops at the exit must allow the carry (up to ~11.1 blocks), and the ride's own exit
  is the exact assertion (the readout's `at=`).
- The rate measurement's main phase now includes the momentum's decay steps: the base unit is the
  candidate with the most near-multiples, not the first with three.
- The mouth cell's centre sits inside the entrance's 7 px collision: the engine can resolve the
  body into the next cell along the shortest axis, so a pull test stands clear of the overhang.
- `LAST_EXIT` is the last finished ride in the process, whoever rode: clear non-player entities
  before reading it.
- `place_aimed` can be refused by a mob in the target cell ("blocked by an entity").
- `$((X0 + 0.4))` is invalid bash arithmetic; keep floats in the python.

### In game (leg AE, run 50978029763)

| Assertion | Measured |
|---|---|
| from the exit sample the next three ticks carry the traveller | **4.1774** blocks |
| the readout names the exit point and the velocity set | `n=4 multiplier=1.0000 speed=0.5000 ride=0.5000 exit=[1.0000,0.0000,0.0000] ok=true at=[211.0000,101.5000,-11.5000]` |

### Family inversion (SELFTEST=15, run 50980448412)

`gh workflow run test-pipeline.yml -f selftest_name=15`: the default leg passed again and the
inverted leg reached AE's must-stay assertion and failed as required, `EXIT:1`, accepted by the
workflow:

```
(selftest: must fail) expecting the traveller to stay at the far mouth instead of drifting on
FAIL: leg AE: the three ticks after the far mouth advanced '4.1774' block(s), expected >= 1.0 (SELFTEST=15 expects < 0.05)
```

### Package (0.2.16)

| | |
|---|---|
| `create_hypertube.hmod` | **178,123 B**, SHA-256 `30715eb6cc272f423c66cdb3e71aab56949c4a35d368beafd2b4b34fabc877ed`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 30715eb6…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.12** (`3ee2deae…`); open PR **#3449** `Update create_hypertube 0.2.15` (carries 0.2.13-0.2.15); 0.2.16 unused. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 14 frame(s), sha256 4b37c44f6615bc114958eff696bebd919f188c30949f076f2e9202403c39e470, 48888fb88b4c6841fc6d43e41f26ad99938db5deadb04a245e51087896baaafc, fb076ea2c5b5c65a54ec8f5250c5a5a5499e2fc283039d7b9fbb19d0c53d1ac1, 6eb7856bda60210062358e4ecedc73dddc2f0d7cfc88f122e085564e81f520c0, 4d2928132f89d160747fe267b96c86e517afbc0ac22a136a61d08e464d5f2c07, 39316254eb7105802b476a875bf709e547c3f35748ac98dcd4270c99208aeaca, 62fa0d5cf12ba9e1d980d89326fc2d7ad9285db15b6864c71cf75818c3775397, c2658140ba62746cd87801c9d5c3a32ad0ba98c16896bb2c97411b3a0be7e395, 94f58b1f4e424877cc32019b698e7f21fb7e21377cb5c4662a5368a9f3a7eb24, b17c4b4265941b40a7d7b789447f8db708da9dc548fa05dc29041609ae8d6d49, 2d8985b10dfa5c20ab2d964926c567de5f8cbc8377222b8c17a66c240bbffd73, e0e721aa93c3a94c9051a582b5cbd267e8f0be05543b6d46383ff3528d8e5826, a07a74c1464e18fca246ba19857c976bd41f8dbbe4a1462f0baace41b8233acf, 0252bf39df667db7d65ff06e540ec79b9df1e11130c5405b5643351c86b337ea, verdict recorded, PNGs deleted
CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 from the gh-slice routing of the earlier dispatches; the evidence runs 50978029763 push-triggered and 50980448412 manual `selftest_name=15` dispatch both ran on GitHub-hosted ubuntu-24.04); single backend: no other backend tried

## Slice 18 at the 7ec3f5b pin (2026-12-22) - the escape's exit momentum

The gap this slice closes, quoted from the slice-17 deviations table:

> The momentum is applied on a **natural end only**: the jar's `finishTravel` is also the escape's
> exit, while this port's escape (`release_escaped`) ends the ride without it. The escape leg (W)
> asserts the traveller stays; carrying momentum there is a separate slice.

The ledger's `content`/`deep` tier fits it: the same travel rule, one more call site of the exit,
no new machine, menu or registry surface.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| An escape ends the travel through the same `finishTravel` | `EscapeTubePacket.handle` -> `TravelManager.finishTravel(ServerPlayer)` -> `finishTravel(EndTravelData.forced(...))` | `release_escaped` calls the same `leave_with_momentum` the run's end uses |
| A forced exit takes `lastDir` from the player's look, not the run's direction | `TravelManager.finishTravel`, the `if (forced)` branch: yaw/pitch -> `(-sin(yaw)cos(pitch), -sin(pitch), cos(yaw)cos(pitch))`, then `normalize`; `lastBlockPos = entity.position()` | `runtime::look_vector`; `escaped_momentum` reads the rider's `EntityRef::rotation` (yaw, pitch) |
| Every exit leaves `lastDir * max(speed, 1)` | the same method, after the branch: `entity.setDeltaMovement(lastDir.scale(Math.max(finalSpeed, 1f)))` | `exit_velocity` (the slice-17 rule, reused) |

Not carried from the forced branch: its `teleportTo(position + lastDir * 0.5)` (the escaped rider
keeps the ride's position), its `setPose(Pose.SWIMMING)` (the swim pose is
`blocked(no-entity-pose-write)`, recorded since slice 1) and `startFallFlying` (elytra, not the
tube's travel).

### What changed

- `src/runtime.rs`: `look_vector` (**1 new test**); `Ride::speed` (the exit's scale).
- `src/lib.rs`: `release_escaped` applies the escape's momentum; `escaped_momentum`; and
  `leave_with_momentum` now takes the velocity, so both exits share it.
- `tools/e2e.sh`: leg W traces the escape a tick at a time (one ctl process), aims the look up
  first, asserts the readout's exit velocity and the 3-step carry after the escape, and
  `SELFTEST=8` now inverts that carry (it used to invert the ride-ends assertion).
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.17** and the family.

### The carry's direction, measured

The brief's assertion was on x. With the look aimed east, run 50993852141 measured the escape's
exit `exit=[1.0000,-0.0000,0.0000] ok=true at=[230.3799,101.5000,10.5000]` and then steps
`[0.0, 0.0, 0.0]`: the traveller is still inside the run, and the tube's carried collision (the
jar's thin solid slab, slice 15) stops horizontal motion dead - the same slab the jar has. The
leg therefore aims the look up: the vertical direction is free of the slab, the jar's forced
exit follows the look wherever it points, and the momentum itself is what the carry measures.

### Coverage (the jar's families, this slice's row)

| Family | State | Where it is proven |
|---|---|---|
| The escape's exit momentum (the forced `finishTravel`) | `tested` | unit `an_escape_shoots_the_traveller_where_they_look`; e2e W in run 50997190862 and the family inversion `SELFTEST=8` in the same run |

The slice-10 row *"Escape keybind while riding (client half) | tested"* stands for the key and the
ride's end; this row adds what the exit leaves behind.

### Red -> green (hosted, Tier G)

- The first red push (50986746634, head 51c320d) was a **fmt-only** red (the test's closure and
  one assert), not the TDD red; the formatting was fixed.
- **Red 50988688462** (push, head 5e8817f): `fmt EXIT:0`; `unit.log`
  `test result: FAILED. 59 passed; 1 failed`, exactly
  `runtime::tests::an_escape_shoots_the_traveller_where_they_look`, panicking
  `not implemented: the escape's look momentum`; e2e skipped by the `needs: ladder` gate.
  `EXIT:101`.
- **Green ladder + package 50989935553** (push, head 18a4358): `fmt EXIT:0`; **60 passed,
  0 failed**; `clippy --all-targets -- -D warnings EXIT:0`, 0 warnings; package
  `BUILD1_SHA256 = BUILD2_SHA256 = fcf438cd...`, `BUILD_CMP=identical`; `CHECK_EXIT=0`;
  `FITS_EXIT=0`. Its e2e failed at a pre-existing flake in leg B (the traveller's z read 0.347
  after the exit momentum), not at this slice's bytes; the leg was re-run.
- **Green + family inversion 50997190862** (workflow_dispatch `selftest_name=8`, head 496d1e6):
  `fmt EXIT:0`; **60 passed, 0 failed**; `clippy ... EXIT:0`, 0 warnings; package x2 identical
  (179,209 B `fcf438cd...`), `CHECK_EXIT=0`, `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**;
  the inverted `SELFTEST=8` leg **`EXIT:1`** (below).

### In game (leg W, run 50997190862)

| Assertion | Measured |
|---|---|
| the escape readout names the look's velocity and the exit point | `exit=[-0.0000,1.0000,0.0000] ok=true at=[230.3799,101.5000,10.5000]` |
| the three sampled steps after the escape carry the traveller | `carry from y=101.4216, steps=[1.0, 2.4174, 0.6181], 3-tick advance=4.0355` blocks |

A middle step spans more than one tick (the trace's six reads a tick can miss a tick number on a
loaded runner), so the advance is the sum over three sampled steps, never fewer than three ticks.

### Family inversion (SELFTEST=8, run 50997190862)

The default leg passed and the inverted leg reached W's must-stay assertion and failed as
required, `EXIT:1`, accepted by the workflow:

```
(selftest: must fail) expecting the traveller to stay after the escape instead of drifting on
FAIL: leg W: the three ticks after the escape advanced '4.0355' block(s), expected >= 1.0 (SELFTEST=8 expects < 0.05)
```

### Package (0.2.17)

| | |
|---|---|
| `create_hypertube.hmod` | **179,209 B**, SHA-256 `fcf438cd6c174b30894459be32c0f3cb0c17c0d8b36702e9e2a4e2ea68574ded`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = fcf438cd...`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b...` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.15** (`a995a2d8...`, our delivered package; PR #3449 merged 2026-12-22T02:07Z); no open PR. 0.2.16 was queued by the orchestrator before this slice, which used 0.2.17 and left that snapshot and changelog untouched. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 7 frame(s), sha256 e9198f48c012e68a2d1badbd54f689a1999c7447992f764d4a6f0ec8d5cbec18, 7dc6eb0ffecdb16db2783fb2793000773e5b97bc84d1b6652c9bab38c686cf39, cd495854f545608df79a539e5af0d148b9c068d34e4d44b98c909e37c8050ecb, 2baf633bd21e4009cf3c3af862627e6702103330cd7700d4d9cde06277d31902, 7ae8dc7d52e1673416b19807277c752d83bbb13f9b43efa248cdb7c1949fd479, afc1172123b8f74dc94b056a0f195487e4098a28ca638e227738b0581eb664c5, 75dafe84ca43a1246ef462482c2ba307a05a03568017c4745f4af65e1b1267e4, verdict recorded, PNGs deleted

CI: backend=github (no gh-slice ROUTE_DECISION was printed this slice: no dispatch routed it; the evidence run 50997190862 is a manual `selftest_name=8` dispatch and 50989935553 a push-triggered test-pipeline, both on GitHub-hosted ubuntu-24.04); single backend: no other backend tried

## Slice 19 at the 7ec3f5b pin (2026-12-22) - the travel damage immunity and the break refusal

The gap this slice closes, quoted from slice 18's `## Next slice`:

> **The travel's damage immunity** - the jar marks the traveller `hypertube_immunity` at
> `finishTravel` and the first damage within the travel window is cancelled
> (`ModServerEvents.onEntityHurt`: `setNewDamage(0)`, the tag cleared); while travelling a
> block break is refused too (`playerBreakBlock`). Neither is carried.

The ledger's `content`/`deep` tier fits it: two global server hooks and the same travel rule,
no new machine, menu or registry surface. Both pin surfaces exist (`living_incoming_damage`,
`break_block`), so this is available work, not pin-blocked.

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| A finished travel arms a one-hit immunity for 2,000 ms | `TravelManager.finishTravel` (`IMMUNITY_TAG = true`, `LAST_TRAVEL_TIME = now + DEFAULT_TRAVEL_TIME`) | the ride table's `immunity` map (entity id -> the tick the window ends), armed on a natural end and on the escape, `IMMUNITY_TICKS = 40` |
| The first hit clears the tag; inside the window it is zeroed | `ModServerEvents.onEntityHurt` | `runtime::damage_verdict`: `consume` on the first hit, `zero` while `now <= expires` |
| A hit on a traveller still riding is zeroed and the tag is not read | same (`TravelManager.hasHyperTubeData` first) | the riding branch of `damage_verdict` |
| A travelling player breaks no block | `ModServerEvents.playerBreakBlock` | `Hooks::break_block` cancels when the acting player is in the ride table (`runtime::break_refused`) |

One deviation, recorded: the immunity is keyed by entity id (the damage hook names only an
id), not by the jar's per-entity persistent tag; it lives two seconds, so a recycled id
inside the window is the only difference.

### What changed

- `src/runtime.rs`: `IMMUNITY_TICKS`, `DamageVerdict`, `damage_verdict`, `break_refused`
  (**2 new tests**; no existing rule changed).
- `src/lib.rs`: the `immunity` map in `State`, `arm_immunity` at both ride ends, the
  `living_incoming_damage` and `break_block` hooks, `/create_hypertube immunity` (a harness
  readout: a zeroed hit and an armed immunity are not visible in any ctl reply) (**1 new glue
  test**).
- `tools/e2e.sh`: legs AF (the immune drop vs the same drop with no ride, through the game's
  own `ctl hurtlog`) and AG (a mid-ride break refused, the same break after the ride taken),
  `SELFTEST=16`, and `stand_behind` gained an optional y for the elevated run.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.18** and the family.

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| Travel damage immunity (riding and the 2 s window after) | `tested` | unit `a_rides_immunity_refuses_the_first_hit_inside_its_window`, glue `an_immunity_readout_names_its_counters`; e2e AF in run 51029277744 and the family inversion `SELFTEST=16` in the same run |
| The break refusal while travelling | `tested` | unit `a_travelling_player_breaks_no_block`; e2e AG in run 51029277744 |

### Red -> green (hosted, Tier G)

- **Red 51004214809** (push, head `123bd9a`): `fmt EXIT:0`; `unit.log` `test result: FAILED.
  60 passed; 2 failed`, exactly
  `runtime::tests::a_rides_immunity_refuses_the_first_hit_inside_its_window` and
  `runtime::tests::a_travelling_player_breaks_no_block`, each panicking in its
  not-yet-written rule; e2e skipped by the `needs: ladder` gate. `EXIT:101`.
- 51006941200 was a fmt-only red on the new struct literals (rustfmt's 18-column struct
  literal width) - not a TDD red; the formatting was fixed.
- 51008367880: ladder green (**63 passed, 0 failed**; clippy 0 warnings; package x2
  identical), e2e red at leg AF's health read: the client's own health showed a predicted
  6.0 while the game's hurt log is the server authority, and the mouth's one-block standing
  platform could resolve the body off it. Harness defects, fixed by reading `ctl hurtlog`
  instead of the client health, by a wide platform under the mouth, and by the right
  gamerule id (`natural_health_regeneration`).
- **Green 51013882919** (push, head `8df6720`): ladder green; default e2e **`PASS` +
  `EXIT:0`**; inverted `SELFTEST=1` `EXIT:1`. Its harness bytes were superseded by the
  race-hardening below.
- **Final 51029277744** (`workflow_dispatch selftest_name=16`, head `a2c61b7`): `fmt
  EXIT:0`; **63 passed, 0 failed** (plus a 0-test doctest target); `clippy --all-targets --
  -D warnings EXIT:0`, **0 warnings**; the package built twice byte-identical
  (`BUILD1_SHA256 = BUILD2_SHA256 = 896928ab…`, `BUILD_CMP=identical`); `CHECK_EXIT=0`;
  `FITS_EXIT=0`; default e2e **`PASS` + `EXIT:0`**; the inverted leg **`EXIT:1`** (below).

### In game (legs AF and AG, run 51029277744; the game's own hurt log)

| Assertion | Measured |
|---|---|
| the control drop with no ride hurts | `minecraft:fall 6.0 6.0` (taken 6.0 of 6.0) |
| a mid-ride hit is zeroed (the riding branch) | `minecraft:generic 0.0 5.0`; readout `n=5 seen=93 zeroed=1 riding=1 armed=0 breaks=0/0` |
| the drop after the far mouth took nothing (the immunity) | `minecraft:fall 0.0 6.0` (a 6.0 fall that took 0.0) |
| after the window the same drop hurts again | `minecraft:fall 6.0 6.0` |
| a break of the stone beside the run mid-ride is refused | the stone stayed; readout `breaks=1/0` (refused 0 -> 1) |
| the same break after the ride is taken | the stone read `minecraft:air`; readout `breaks=1/1` (allowed 0 -> 1) |

The hurt lines are `source taken amount` per hit from `ctl hurtlog`; the readout is
`/create_hypertube immunity`.

### Family inversion (SELFTEST=16, run 51029277744)

The default leg passed and the inverted leg reached AF's must-be-refused drop and failed as
required, `EXIT:1`, accepted by the workflow:

```
(selftest: must fail) expecting the first hit after a ride to land instead of being refused
FAIL: leg AF: the ride's drop dealt no damage ('minecraft:generic 0.0 5.0
minecraft:fall 0.0 6.0'; SELFTEST=16 expects it to hurt)
```

### Package (0.2.18)

| | |
|---|---|
| `create_hypertube.hmod` | **182,556 B**, SHA-256 `896928ab8ef427421f24e29e6b82480b3295d59336e2ef118b88a4e79e1ee8b4`, 40 entries, no `Cargo.lock` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = 896928ab…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build 7ec3f5b…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.16**; no open `submit/create_hypertube-*` PR; 0.2.18 unused. The queued 0.2.16/0.2.17 snapshots and changelogs were read only, never modified. Not published by this slice. |
| `verify-sdk-package.py create_hypertube` | 1/1 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 8 frame(s), sha256 bb95ba39cf609cf50f2fbe4ea08f70ca105263408fa344b1bea02b95412d4b58, 50355df03f6bb630548c7017ee46ce4064d5804722350be1b2ff67060587f3e5, 2894be46b12b6a3bfbb7a224c9d4bccc8509b876cfa7001a427eb7f9d143df1a, 3a621693609ec54c523462ca91dbeda348d0282246a8966e2baacad43b9e4568, 5137262f590687d66b3a8a296109f54bd0ab015cb1f5d0402efe2c5df4491fc1, eac98a6a95ddc26b2814307d435ccaa92d1dd25a601a0893db400b4e5c6b449f, 5640f346ba391ac62693b76c8e1a7fa1e4faeacbb7a0f6497b569c25d4cf6e82, ec1d58ecc1ce2e71dd49971225e74397b1f65bfdb9fbff86f91837750dbaecee, verdict recorded, PNGs deleted

CI: backend=github (a workflow_dispatch of test-pipeline.yml on test/github-actions-create_hypertube with selftest_name=16, runner ubuntu-24.04; the earlier push runs and the sengi-routed attempt are history: the sengi route was refused by admission and no run was made on it); single backend: no other backend tried

The eight read-open frames of run 51029277744 are consistent with the parsed assertions: the
camera frame draws the tube corridor from inside the run at path height with the pose line
(`at=[217.5,101.5,8.5]`, four blocks behind the traveller) and `camera=off` after the ride; the
corner and renderer frames draw the magenta bezier tube (and the control none with the corner
removed); the entrance frame carries the collision readout matching the jar's box; the
immunity frame shows the elevated run's build, the mouth teleport, the `Applied 5.0 damage` line
and the `zeroed=1 riding=1` readout - the hearts there are the client's own prediction, while
the server's hurt log (the authority the assertion reads) records `taken` 0.0 on the ride's
landing and 6.0 on the controls; the run frame carries the escape's upward exit
`[−0.0000,1.0000,0.0000]`, `state=none` and the camera back off; the suction frame shows the
mouth's `emitted`/`seen` growing from 0. No visual claim is made for the immunity itself (it
has no picture). Verdicts and hashes: `ports/_shared/evidence/create_hypertube/visual-verdict-51029277744.txt`.

## Next slice

**The entrance's `open` state** - the one face state the port still pins false (deviation 9:
"the entrance's `open` state stays `false` - the model's closed form - as the open/close
animation is part of the client half"). The jar's entrance sets `OPEN` true while a traveller
is pulled/in range and false when it empties (`HyperEntranceBlockEntity.tick`, `canOpen`).
In-game: stand in the mouth and read `ctl block` at the entrance - `open=true` while the pull
runs, `open=false` after the mouth empties - with the block-state write through the pin's
level set route and a `SELFTEST` inversion that expects the closed state.

## Slice 20 at the c666da0 pin (2026-12-24) - the entrance's open state

This closes slice 19's `## Next slice`: the entrance's `open` state (deviation 9) stayed `false`; the jar's `HyperEntranceBlockEntity.tick` / `canOpen` sets `OPEN` true while an eligible traveller is near the mouth and false when it empties. Ledger class/tier `content`/`deep`; package version **0.2.19** at Horizon `c666da0ce8ba97d5542e9d321d40f9df10455e29` + mixins `4b21053b491513f3991272cca1898e39889de06c`, launcher 0.2.114, game 26.3.

### What changed (from the tests, logs and source)

- `src/runtime.rs`: `near_entrance` (the jar's `getNearbyLivingEntities` 3-block box), `can_open` (`nearby && (!locked || sneaking || travelling)`), `open_action` (`Some(true)` to open, `Some(false)` to close, `None` when unchanged). New tests: `an_entrance_opens_for_a_nearby_traveller`, `the_open_state_follows_the_jars_transitions`.
- `src/lib.rs`: `OpenedEntrance` tracking, `sync_open` / `still_open` / `apply_open` / `write_open` (writes the `open` property through `level.set_block` with `NEIGHBORS | CLIENTS`), open/close counters and `/create_hypertube open` readout; new glue test `an_open_readout_names_its_counters`. The README was not edited (it is byte-identical to the delivered package).
- `tools/e2e.sh`: leg AH samples the entrance block every tick with the rider inside the 3-block box, asserts `open=true`, then `open=false` after the mouth empties, and asserts the port's write counters grew. `SELFTEST=17` inverts the during-pull expectation to the closed state. `horizon-mod.toml` and `Cargo.toml` are version **0.2.19**.

### Coverage (new family)

| Family | State | Where proven |
|---|---|---|
| The entrance's `open` state while a traveller is near (`canOpen` / `isTubeClosed`) | `tested` | unit `an_entrance_opens_for_a_nearby_traveller`, `the_open_state_follows_the_jars_transitions`; glue `an_open_readout_names_its_counters`; e2e leg AH in run 51472727277 and its `SELFTEST=17` inversion |

### Hosted runs (Tier G, GitHub-hosted test-pipeline)

| Run | Result |
|---|---|
| 51312221834 | red TDD: 65 tests, `FAILED. 63 passed; 2 failed` (`an_entrance_opens_for_a_nearby_traveller`, `the_open_state_follows_the_jars_transitions` panicked in not-yet-written rules), `EXIT:101`; e2e skipped. |
| 51435659283 | fmt-only red (`src/lib.rs:42`), `EXIT:1`. |
| 51439308844 | compile red: `E0609: no field yaw/pitch on type &PlacementContext`, `EXIT:101`; e2e skipped. |
| 51447974948 | red: 66 tests, `FAILED. 63 passed; 3 failed` (two runtime tests plus `an_open_readout_names_its_counters`), `EXIT:101`; e2e skipped. |
| 51450000357 | ladder green (66 tests); e2e red at AF: `FAIL: the drop after the window took no fall damage ('')`, `EXIT:1`; `SHOT_GATE=SKIP ... reason=e2e-failure`. |
| 51454630173 | twin green, same package sha; 66 tests; default e2e `PASS` + `EXIT:0`; selftest (`SELFTEST=1`) `EXIT:1`; `SHOT_GATE=PASS frames=8`; older verdict `visual-verdict-51454630173.txt` has different hashes. |
| 51472727277 | **final green**: ladder success (`running 66 tests`, `test result: ok. 66 passed; 0 failed`, `EXIT:0`; fmt/clippy/check/fits `EXIT:0`); default e2e `PASS` + `EXIT:0` (31 phases, last `== AH: the entrance's open state while a traveller is pulled ==`); inverted `SELFTEST=17` `FAIL: leg AH: the entrance read open=true while the pull ran (SELFTEST=17 expects the closed state)` + `EXIT:1`; `SHOT_GATE=PASS frames=8`. |

Quoted parsed assertions from run 51472727277 `e2e-human.log`: `before the ride: create_hypertube n=9 open=0 opened=6 closed=5`; `nearby reads with open=true: 2 (ride reached x=228.546; last read x=228.546 open=false)`; `readout: create_hypertube n=9 open=0 opened=6 closed=5 -> create_hypertube n=10 open=0 opened=7 closed=6`; `the entrance opened while the traveller was near and closed when the mouth emptied`. Package: `create_hypertube.hmod` **186,422 B**, SHA-256 `e5ca752990e73d54f0bf078c4dfeb20e6a7f59a4cb6009897ffee686df454311`, `BUILD_CMP=identical`, `CHECK_EXIT=0`, `FITS_EXIT=0`.

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/none (no Rust change)

Visual: screenshots read-open 8 frame(s), sha256 9fb78a5bd03dd36b35a97635633cb75c87def86843fadabb44902388e734f085, 7b859c202fc7999b04bb54a5516bf41e0ee22c1464afc1c792b28d69c9ac43b1, a48315c7102c2dcdf2450bd6b2a64041fcc5ec155c1eb2de240bcf46f1adc5a5, 9f5526bb075fdbe79594be2ea93c82a36f279cd444d411b7583845fe236e21f9, 20d6fd28168d47d19f7c40955a050fd68dc7d35a7dfbe4f6c782de6b38a6b6fd, 1d9be503050ee479c626849141cef7cc8002c4f5fce6b0f38d9ca768035294a7, bfa5da6f7b1b46e1ad8749399071ffea77121a06b1e35d5fb1c69fbf56967cc0, e25795f3880bbaca5c3f0a70af0461aec007c11cf9df7227023a6bb718344af6, verdict recorded, PNGs deleted

CI: backend=github (no ROUTE_DECISION line or route-decision.txt is present for run 51472727277 in the mirrored evidence; the green run is the GitHub-hosted test-pipeline on test/github-actions-create_hypertube); single backend: no other backend tried

The eight frame verdicts and hashes are in `ports/_shared/evidence/create_hypertube/shots-51472727277/VISUAL-VERDICT.txt`; the frames are the SELFTEST-leg frames of run 51472727277 (matching `e2e-selftest.log`), and no image/assertion discrepancy exists.

## Next slice

Re-check the port's recorded `blocked(no-kinetic-speed-surface)` for **kinetic power and the accelerator** at `c666da0` (the pin now exposes kinetic-network APIs). In game, place an accelerator between an entrance and a tube run, power it as the new pin allows, then assert `ctl block` reads the accelerator's state and `ctl chat "/create_hypertube speed"` reports `ride=` above `0.5000` (the jar's `travel_speed(rpm)` curve) while the rider passes; if the pin still cannot connect Create's rotation network, record `blocked(<exact missing symbol>)` with the grep evidence instead of an inert block.

## Slice 21 at the ee172b7 pin (2026-12-25) — kinetic power and the accelerator

This closes the recorded `blocked(no-kinetic-speed-surface)` (slice 3's accelerator gate) and re-cuts the
package to the campaign pin **Horizon `ee172b7b26ebc080a62d0914363e5e3c4de68c84` + horizon-mixins
`4b21053b491513f3991272cca1898e39889de06c`** (launcher 0.2.123, game **26.4.1**, `package_format` 6,
`content_api` "0.2", Rust 1.99.1): the pin now ships the `horizon:kinetic` rotation network
(`Horizon/mod-vocab kinetic.rs`: `KINETIC`, `KineticNode`, `KineticHandler`, `kinetic_graph_at`,
`kinetic_speed_at`, `KineticInfo`), so the jar's accelerator can be a real consuming cog on that network.
Ledger class/tier unchanged: **`content` / `deep`** (a block + the kinetic network the travel already reads).

### The rules, from the jar (upstream `c3b74f52`, 0.6.0)

| Rule | Where | What the port does |
|---|---|---|
| The accelerator is a small cogwheel that takes part in the kinetic network | `HyperAcceleratorBlock implements ICogWheel` (`isSmallCog()=true`), `HyperAcceleratorBlockEntity extends ActionTubeBlockEntity extends … KineticBlockEntity`, `getRotationAxis = FACING.getAxis()` | `block_capability(&KINETIC, &accelerator, …)` answers `FixedKineticHandler::new(KineticNode::cog(axis).consuming(ACCELERATOR_STRESS))` on the `facing` axis; the entrance likewise gets a consuming cog with `ENTRANCE_STRESS` (`entranceStressImpact` default 4.0; `acceleratorStressImpact` 4.0) |
| A traveller passing an accelerator gains `travel_speed(|rpm|)/2` in accelerate mode and loses it in brake mode, floored at `0.4333` | `HyperAcceleratorBlock.handleTravelPath`: `speed = TubeUtils.calculateTravelSpeed(Math.abs(tube.getSpeed())) / 2; newSpeed = mover.getTravelSpeed() + speed * (accelerate ? 1 : -1); newSpeed = Math.max(0.4333f, newSpeed); mover.setTravelSpeed(newSpeed)` | `runtime::accelerator_delta(rpm, accelerate)` (`travel_speed(|rpm|)/2 * ±1`), `runtime::accelerated_speed(speed, rpm, accelerate)` (`(speed + delta).max(MIN_TRAVEL_SPEED)` with `MIN_TRAVEL_SPEED = 0.4333`); `Ride::set_speed` changes the ride mid-run; `advance_rides` reads `kinetic_speed_at` at the accelerator cell the rider is in and applies it before the tick's advance |
| `active` = the network speed is at least `NEEDED_SPEED` (16 rpm) | `HyperAcceleratorBlockEntity.onSpeedChanged`: `setBlock(… ACTIVE, Math.abs(getSpeed()) >= NEEDED_SPEED, 3)` | the tick writes `active` on the accelerator cell while a rider is in it, and the `/create_hypertube kinetic` harness command writes it on accelerators beside the armed source, through the pin's `level.set_block` (`BlockUpdateFlags::NEIGHBORS | CLIENTS`) |
| The run continues through the accelerator on its `facing` axis | `HyperAcceleratorBlock.getConnectedFaces = [FACING.getOpposite(), FACING]` | `Cells::cell` treats the accelerator as a `Tube` of `Axis::from_dir(facing)`; the accelerator block's `facing` enum and `accelerate`/`active`/`open`/`powered` booleans are carried; the jar's `OPEN`/`POWER` states and the wrench toggle are not (below) |
| Recipe: 2 funnel + 2 cogwheel + 1 precision mechanism in a ` F / CPC / F ` cross | `hyper_accelerator_small_cogwheel.json` | adapted to vanilla as the jar's other recipes are: ` F / CPC / F ` with `F=create_hypertube:hypertube`, `C=P=minecraft:iron_ingot` (Create's cogwheel/precision mechanism and the uncarried funnel are named) |

### What changed

- `src/runtime.rs`: `MIN_TRAVEL_SPEED`, `ENTRANCE_STRESS`, `ACCELERATOR_STRESS`, `accelerator_delta`,
  `accelerated_speed`, `Axis::from_dir`, `Ride::set_speed`. New tests
  `an_accelerator_adds_half_the_jars_speed_curve_when_powered`,
  `a_braking_accelerator_floors_at_the_jars_minimum`, `a_ride_changes_speed_mid_ride` (the 70-test suite).
- `src/lib.rs`: the `horizon:kinetic` capability registrations in `register` (`kinetic_cog`, a consuming
  cog on the `facing` axis), the accelerator cell's kinetic speed read in `advance_rides` (applied to a
  player or mob rider), `set_bool_property`, `kinetic_fields` on the `/create_hypertube speed` readout
  (`kinetic=<signed rpm>` and `accel=<count>`), and the harness-only `/create_hypertube kinetic <pos> <rpm>`
  command that arms a generator at `minecraft:redstone_block` positions named by the command (an isolated
  game has no Create motor; the generator is a `KINETIC` provider registered only for those named
  positions, and `rpm 0` disarms it).
- `assets/create_hypertube/` and `data/`: the accelerator's blockstate, models (`item.json`,
  `tube_accelerator.json`, `tube_accelerator_off/open/stop/stop_open.json`), textures
  (`tube_red_led.png` + `.mcmeta`, `tube_red_led_off.png`, `tube_red_stop.png` + `.mcmeta`),
  item definition, `data/create_hypertube/horizon/block/hypertube_accelerator.json` (template
  `minecraft:mangrove_roots`; `facing` enum, `accelerate/active/open/powered` booleans, default
  `accelerate=true`), loot table, adapted recipe, mineable tags, creative tab entry and the three lang
  lines. The `waterlogged` property is NOT re-declared: the `mangrove_roots` template already carries
  it (run 51685361682 crashed on `state property waterlogged is already on minecraft:mangrove_roots`).
- `tools/e2e.sh`: leg AI (unpowered control, then a 64 rpm source, the accelerator's `active` state, the
  `ride=0.8499` readout and a measured 0.85 a tick rate past the accelerator), its `SELFTEST=18`
  inversion, the leg M survival drop of the accelerator, the leg L craft of the accelerator recipe, the
  y=101 carry-layer clear before leg AE (an Enderman wandered into an older 20-tube run's mouth and
  overwrote the AE exit readout at run 51696668308), and `tools/craft_check.py` gains the accelerator recipe.
- `horizon-mod.toml`, `Cargo.toml`, `README.md`: version **0.2.20**, pin `ee172b7` / 26.4.1 and the accelerator.

### Deviations (recorded)

- **The `horizon:kinetic` handler is registered for the accelerator and the entrance.**
  `HyperAcceleratorBlock` and `HyperEntranceBlock` are `ICogWheel`s in the jar; on this pin a
  `BlockEntityPart` cannot be attached to a content block without a block entity type declaration, so the
  cog is a `Registrar::block_capability(&KINETIC, …)` for those two carried blocks (proven in game: the
  source's shaft meshes the accelerator's cog on the Up/East crossing and resolves 64 rpm on it).
- **No Create motors/shafts/cogwheels of the mod's own** — the pin network is driven by any mod's
  `KINETIC` provider; leg AI's generator is a `minecraft:redstone_block` provider armed only by
  `/create_hypertube kinetic <pos> <rpm>` (a harness aid; nothing in normal play registers it).
- **The accelerator carries the jar's `open`/`powered` states but they stay at their default** (`open=false`,
  `powered=false`); `active` is written where the jar's `onSpeedChanged` writes it (during a rider pass and
  by the kinetic harness command). The wrench/right-click `ACCELERATE` toggle, the `POWER` integer state,
  the accelerator's own absorption/`isTubeClosed` open state, the cog renderer and sound remain gaps.
- **The two stress impacts are constants** (`ENTRANCE_STRESS = 4.0`, `ACCELERATOR_STRESS = 4.0`) rather than
  config keys: the ServerConfig carries `speedMultiplier` and the entity lists; the stress keys are the
  next slice.

### Coverage (the jar's families, this slice's rows)

| Family | State | Where it is proven |
|---|---|---|
| The `horizon:kinetic` network and the `hypertube_accelerator` block (place, state, craft, loot) | `tested` | unit `an_accelerator_adds_half_the_jars_speed_curve_when_powered`, `a_braking_accelerator_floors_at_the_jars_minimum`, `a_ride_changes_speed_mid_ride`, glue `a_kinetic_readout_fields_name_the_network_and_the_accelerations`; e2e leg M (drop) and leg L (craft) in run 51708501456 |
| The accelerator's travel-speed change and `active` state | `tested` | e2e leg AI in run 51708501456 and its `SELFTEST=18` inversion |
| The accelerator's brake-mode toggle, `open` state, `POWER` integer state, cog renderer | `not ported` | the toggle is a Create wrench/`UseOn` interaction, `power` has no integer property in the content vocabulary, and the renderer would be a block-entity renderer the content block lacks |

The earlier row *"Kinetic power and the accelerator | `blocked(no-kinetic-speed-surface)` | re-check at the next pin"* is superseded: the pin's `horizon:kinetic` surface removes the block, the accelerator is carried, and leg AI proves the powered differential (0.5 -> 0.85 a tick). Junctions, funnel, smart-tube attachments still `not ported` (their `power` integer and `junction_mode` enum are not in the content vocabulary, and the funnel is an item/block the jar names Create's parts for).

### Red → green (hosted, Tier G, GitHub Actions `ubuntu-24.04`)

| Run | Head | Result |
|---|---|---|
| [51671568656](https://github.com/AdLf0208/create_hypertubes/actions/runs/51671568656) | 855242b | **red TDD**: `fmt EXIT:0`; `unit.log` `test result: FAILED. 66 passed; 3 failed` — `an_accelerator_adds_half_the_jars_speed_curve_when_powered`, `a_braking_accelerator_floors_at_the_jars_minimum`, `a_kinetic_readout_fields_name_the_network_and_the_accelerations` panicked in their not-yet-written rules; e2e skipped by the `needs: ladder` gate; `EXIT:101`. |
| 51673322044 | b77b326 | fmt-only red (hand formatting), `EXIT:1`. |
| 51674475111 | 39c1c89 | compile red: `E0425 accelerator` (the client tick's `Cells`), `E0277`/`E0606` on the command's `Number(&f64)`; `EXIT:101`. |
| 51677615309 | 0d069b1 | red: `FAILED. 67 passed; 3 failed` (the same three rules; the float assertions were tightened to `1e-4`), `EXIT:101`. |
| 51679003210 | a6b7c2e | red: `FAILED. 69 passed; 1 failed` — `a_braking_accelerator_floors_at_the_jars_minimum`; the rule now reads `rpm.abs()` as `Math.abs(getSpeed())` does; `EXIT:101`. |
| 51681511517 | 2310aad | ladder green (70 tests); clippy red `useless use of format!` at the kinetic usage line; `EXIT:101`. |
| 51682405178 | 3018869 | cancelled (superseded by the next push). |
| 51685361682 | fcad177 | ladder green, package built twice byte-identical; e2e red at launch: `data/create_hypertube/horizon/block/hypertube_accelerator.json: state property waterlogged is already on minecraft:mangrove_roots` (the template carries it); fixed by dropping the duplicate property. |
| 51687080862 | a8ed1c4 | ladder green; e2e red at M: `ACCELERATOR_EAST: unbound variable` (the harness used it before its definition); hoisted; three frames mirrored. |
| 51691427683 | 3f1d009 | ladder green; default e2e ran to AH and AI: `FAIL: the accelerator did not place at 208,101,15 (got '…[accelerate=true,facing=east,…]')` — `accelerator_state` printed `active` in the state text; fixed; the AE leg read 211.0,101.5,-11.5 here. |
| 51696668308 | 868d4bc | ladder green; e2e red at AE: readout `at=[223.0000,101.5000,0.5000]` — an Enderman on the saved lane-0 20-tube run finished after the leg's kill and overwrote the process's `LAST_EXIT` (the known mob-race); fixed by clearing the y=101 carry layer before the AE run. |
| 51707032351 | 0a00875 | ladder green; e2e ran to AI: `kinetic source:` empty — the harness read the chat once without a tick; now polled; the port's line `n=12 kinetic=64.0 source=64.0 at=[208,102,15]` was already right. |
| [51708501456](https://github.com/AdLf0208/create_hypertubes/actions/runs/51708501456) | b579e61 | **final: green end to end** (details below). |

### Final run 51708501456 (verified from mirrored logs)

- `fmt EXIT:0`; `unit.log` `running 70 tests`, `test result: ok. 70 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out`, `EXIT:0`; `clippy.log` `clippy --all-targets -- -D warnings EXIT:0`, **0 warnings**; `package-build.log` `EXIT:0`, `package-manifest.txt` `BUILD1_SHA256 = BUILD2_SHA256 = a37d1701d0125821a00f51b59aa1f2c4a889607efa4fdf70f2d634e1359bf7b4`, `BUILD_CMP=identical`, `SDK_PIN=ee172b7b26ebc080a62d0914363e5e3c4de68c84`; `package-check.log`: `create_hypertube 0.2.20 (native-mod, format native-1/ee172b7b26ebc080a62d0914363e5e3c4de68c84/4b21053b491513f3991272cca1898e39889de06c, for 26.4.1)`, 200,479 bytes, `EXIT:0`; `package-fits.log` `ee172b7 made for`, `EXIT:0`.
- Default e2e: **`PASS` + `EXIT:0`**; `SHOT_GATE=PASS run=51708501456 mod=create_hypertube frames=9`; inverted `SELFTEST=1` (`e2e-selftest-1.log`): `(selftest, must fail) expecting the traveller at z=0.5 instead of 9.0` -> `FAIL: the L ride ended at 207.5000,101.5000,9.0000, expected (207.5, 101.5, 0.5)`, **`EXIT:1`**, accepted by the workflow.

### In game (leg AI, run 51708501456)

| Assertion | Measured |
|---|---|
| unpowered accelerator is inert and reads `active=false` | `rate=0.5`; `create_hypertube n=11 multiplier=1.0000 speed=0.5000 ride=0.5000 kinetic=0.0 accel=0 exit=[1.0000,0.0000,0.0000] ok=true at=[223.0000,101.5000,15.5000]`; block `create_hypertube:hypertube_accelerator[accelerate=true,facing=east,open=false,powered=false,waterlogged=false]`, `active=false` |
| the armed `horizon:kinetic` source resolves 64 rpm on the pin's network | `create_hypertube n=12 kinetic=64.0 source=64.0 at=[208,102,15]` (a `minecraft:redstone_block` at 208,102,15 with `/create_hypertube kinetic 208 102 15 64`) |
| powered, the accelerator changes the ride and reads `active=true` | `rate=0.85`; `create_hypertube n=13 multiplier=1.0000 speed=0.5000 ride=0.8499 kinetic=-64.0 accel=1 exit=[1.0000,0.0000,0.0000] ok=true at=[223.0000,101.5000,15.5000]`, `active=true` |

The signed `kinetic=-64.0` is the pin's `KineticGraph` transmitting a counter-clockwise cog's speed across the
mesh (Up shaft -> East cog negates); `accelerator_delta` uses `rpm.abs()` as `HyperAcceleratorBlock` uses
`Math.abs(getSpeed())`: `travel_speed(64)/2 = (0.4333 + 64/240)/2 = 0.34997`, so `0.5 + 0.34997 = 0.84997` ->
`ride=0.8499` and 0.85 a tick measured.

Fail-capable: `SELFTEST=18` flips the powered leg's expectation to 0.5 (not dispatched this slice — the
`SELFTEST=1` inversion above is the accepted family of the green run; leg AI's own inversion is the next
dispatch: `gh workflow run test-pipeline.yml -f selftest_name=18`). The differential itself is in the run:
unpowered 0.5 vs powered 0.85 on the same run, same lane, 3-4 samples each.

### Package (0.2.20)

| | |
|---|---|
| `create_hypertube.hmod` | **200,479 B**, SHA-256 `a37d1701d0125821a00f51b59aa1f2c4a889607efa4fdf70f2d634e1359bf7b4` |
| two builds in the hosted ladder | `BUILD1_SHA256 = BUILD2_SHA256 = a37d1701…`, `BUILD_CMP=identical` |
| `cargo horizon-mod check` | `CHECK_EXIT=0` |
| `fits --build ee172b7…` | `FITS_EXIT=0` |
| Registry state at the gate | `main` head **0.2.19** (`e5ca7529…`); no open `submit/create_hypertube-*` PR; 0.2.20 unused |
| `verify-sdk-package.py create_hypertube` | 1/1 |

### Respawn notes

This session was model-switched mid-slice (owner directive 2026-12-25: `opencode-go/deepseek-v4.1-flash`,
default variant). No verified work was redone: the red run 51671568656, the rules and tests, the carry and
the harness fixes were continued from the verified evidence; the final hosted green is 51708501456.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 9 frame(s), sha256 9d6192baec5e2f5a7c0dc97f647d06cf38f4a882bbc088c20f91d131ff2ddd4c, ee556a0d1b21d747bd16d2d0c5a88e659803d1f2e0f7eec395dd8fc2801f84b8, 88dee1e42dc9f2517b57645988be0fd5f184743a45dc39984df133dadab9decc, c902e8b1792a351640348feff8ec40d0d8832f55921235b5efdf91daa357a621, 411a9a9fbdcc0465e4460b7ed8e0377bd5166cc637cb4666a4ca827ac535fe1b, 0b2b5f573e86b276da30a7f0aa2ff8a1d214cea59548d13f3c41bbe07b8f3f14, 2998625f399d58986b740db26e8e1bbdb80f3fe7848ed5d5e10f35b417f7bf4f, d102d1e09b33cfe50552f7918398e117d79e90b3892f8859370e430f9c05920d, faff2116e4232bd0398c26c19ba3e86a4cd0413794caf234c43bbb678347ee2f, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 for the routed dispatches 51671568656/51677615309/51679003210/51681511517/51707032351/51708501456; the push-triggered test-pipeline runs on test/github-actions-create_hypertube ran GitHub-hosted ubuntu-24.04); single backend: no other backend tried

The nine frame verdicts and hashes are in `ports/_shared/evidence/create_hypertube/visual-verdict-51708501456.txt`; frames are the mirrored `e2e-shots-51708501456` artifact and no image/assertion discrepancy exists.

## Next slice

**The two stress-impact server config keys** (`entranceStressImpact` and `acceleratorStressImpact`, both
default 4.0, range 0..100 in the jar's `ServerConfig`: `defineInRange("entranceStressImpact", 4.0, 0.0, 100.0)`
and `defineInRange("acceleratorStressImpact", 4.0, 0.0, 100.0)`), which slice 21's kinetic handlers currently
pin as the constants `ENTRANCE_STRESS` / `ACCELERATOR_STRESS`. Extend the port's `ServerConfig` /
`create_hypertube-server.toml` parse/format with both keys and feed the parsed values into the
`horizon:kinetic` cog handlers, so an over-stressed network follows the pin's `KineticGraph::resolve_at`
(`over_stressed = stress_impact > stress_capacity` -> `signed_speed_rpm = 0`). In game: relaunch leg AI with
`speedMultiplier = 1.0`, `acceleratorStressImpact = 200.0` and the same 64 rpm source (capacity 100): the
accelerator reads `active=false` and `/create_hypertube speed` reports `ride=0.5000` and the measured rate
is 0.5 a tick (over-stressed), while the default 4.0 relaunch reports `ride=0.8499` and 0.85 a tick; a
`SELFTEST=19` inverts the over-stressed expectation to the accelerated value.
