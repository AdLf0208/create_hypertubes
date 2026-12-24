# Working on this Horizon native mod

> **Build/test is hosted only:** use `ports/tools/gh-slice.sh` (`test/github-actions-<mod>`);
> the workflow runs fmt/clippy/test, package x2 + check/fits + e2e and uploads `hmod-package-<runid>`;
> `mirror` deploys the `.hmod`. Do not run local cargo/build/test/e2e; see `../_shared/github-actions-pipeline.md`.

This is a **flat SDK package** (mod API 0.2): `horizon-mod.toml` + `Cargo.toml` + `src/lib.rs`
(`impl mod_api::Hooks`) + `src/runtime.rs` (the pure rules and their tests) + `assets/` + `data/`.
Horizon retired the `.hnmod` container in the mod-API merge (#16941), so there is no
`compatibility.json`, `mixins/<id>/`, `horizon-mixin.toml`, plan/injection schema or
`rust-toolchain.toml` here, and none of them should be recreated.

- **`src/runtime.rs` holds the pure rules and their tests** (slice 1 carried the retired bundle's
  file byte-identically; slice 2 appended the traveller rules below it, so the retired copy in
  `_shared/evidence/create_hypertube/retired-hnmod-0.1.0/` is now the historical one). New rule →
  a test in `runtime.rs`; new glue → a private fn and a test in `lib.rs`.

- **The travel is the `server_tick` hook, not a Part** (a run belongs to no single block); the two
  blocks' shapes are `BlockPart`s (`state_for_placement`, `update_shape`). The movement is
  `EntityRef::teleport_to(host, pos, None)` — the handle methods are the mod-facing host API, not
  `ServerHost`'s area methods.

- Only the API the SDK publishes: `cargo horizon-mod hooks <text>` finds the exact method; never
  guess a name, and record an API gap in `notes.md` instead of faking one.

- Keep the port separate from Horizon and horizon-mixins; never modify the pin checkouts, never
  commit binaries, exported sources or Minecraft assets, and never put Mojang files in the tree.

- `python3 ports/tools/check-skills.py --notes ports/create_hypertube` must stay green, and
  `notes.md` records every claim with its command and output.
