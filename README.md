# Create: Hypertube for Horizon

Ride through glass tubes between two entrances. This is a Rust port of
[Create: Hypertube](https://github.com/PedroRok/CreateHypertubes) (Apache-2.0)
for [Horizon](https://github.com/horizon-rust/horizon), Minecraft 26.3.

## What this slice does

- **Hypertube** — place a line of tubes; they join along one axis and draw as
  glass where they connect.
- **Hypertube Entrance** — place it looking along the line you want to travel.
  Stand in the cell behind its mouth and it pulls you in.
- **Travel** — the ride carries you along the run at **0.5 blocks a tick** (the
  jar's speed at its minimum powered speed), and leaves you 1.5 blocks past the
  entrance at the far end. A run shorter than two tubes does nothing, and
  anything that is not a tube (a wall, air) ends the run where it stands.
- **Corner runs** — a run may turn: each tube is followed along the axis its
  own state names, so an L of tubes carries you round the corner and out past
  the far entrance (the jar's curved connections are still not drawn).
- **Every living traveller** — a villager, a cow or any other living entity in the
  mouth rides too, as the jar's default `BLACKLIST` mode says: only
  `minecraft:wither` and `minecraft:ender_dragon` are refused. A spectator, and
  anyone holding sneak, are not pulled.
- **The entity-list config and tag** — `config/create_hypertube-server.toml`
  carries the jar's `entityListMode` (`TAG_ONLY`, `WHITELIST`, `BLACKLIST`,
  `TAG_WITH_BLACKLIST`), `entityWhitelist` and `entityBlacklist`, and the
  carried `create_hypertube:traveller_entities` tag is what the tag modes read.
- **Suction particles** — an entrance with a traveller standing in its mouth
  emits the jar's `create_hypertube:suction_particle`, drawn from the carried
  sprite set and moved by its own provider: it accelerates toward the entrance
  and fades in and out.

Both blocks are walk-through, craftable (copper, glass, iron, a hopper), and in
the creative menu under *Create: Hypertube*.

## What it does not do yet

- **No kinetic power.** Create's rotation network is not linkable, so an
  entrance always runs at its minimum powered speed and **accelerators are not
  ported**.
- **No curves, junctions or splitters** — a turn is a right angle at a corner
  tube; the jar's bezier connections are not carried and a junction block is
  not ported.
- **Only part of the client half**: no detached camera, swim pose, suction
  sound or tube renderer for curves (the suction particles are carried).
- **The other server config keys** (`speedMultiplier`, the stress impacts and
  `tubeCollision`) are not carried: the entrance keeps the jar's minimum powered
  speed and tubes stay walk-through.

The full list, with the reasons, is in [`notes.md`](notes.md); the upstream
behaviour it was built from is in [`FINDINGS.md`](FINDINGS.md).

## Install

One file: `create_hypertube.hmod`. It is the flat SDK package — the blocks, the
models, the textures, the recipes, the loot tables and the code all travel
inside it.

## Build it yourself

The package is built by the SDK's own tool, which fetches the pinned SDK into
`.horizon/sdk/` on first use:

```sh
cargo test                        # the pure travel rules and the glue's tests
cargo horizon-mod build           # -> target/horizon-mod/create_hypertube.hmod
cargo horizon-mod check create_hypertube.hmod
cargo horizon-mod fits create_hypertube.hmod --build 7ec3f5b    # the pin
```

Building a **game** that carries it and running the in-game checks is the hosted
pipeline's job (`ports/tools/gh-slice.sh prepare/dispatch/mirror create_hypertube`
on `test/github-actions-create_hypertube`), which builds the pin game with the
launcher, runs `tools/e2e.sh` and uploads the logs and the package artifact;
[`VALIDATION.md`](VALIDATION.md) keeps the earlier transcripts.

## Licence

The port's code and the carried assets are Apache-2.0, as upstream's are: see
[`LICENSE`](LICENSE) and [`LICENSE-NOTICE.md`](LICENSE-NOTICE.md). The original
art and audio belong to their author, "Rok".
