//! Create: Hypertube — the one `impl Hooks` at the crate root.
//!
//! Upstream's `HyperEntranceBlock.getStateForPlacement` and `HypertubeBlock.getState` are
//! [`BlockPart`] methods on the two carried blocks (`state_for_placement` and `update_shape`), and
//! the travel is the [`Hooks::server_tick`] hook: a run spans many blocks and a traveller, so no
//! single block owns it and it is not a Part.
//!
//! The rules themselves live in [`runtime`], pure and tested by `cargo test` without the game.

pub mod runtime;

use std::collections::BTreeMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, MutexGuard, OnceLock};

use mod_api::{
    self, BlockKey, BlockPart, BlockPos, BlockState, EntityRef, Hooks, Host, LevelHost, LevelRef,
    LevelTicksHost, Registrar, RegistrationContext, ServerHost, ServerTickEvent, ServerTickPhase,
    StateForPlacementEvent, UpdateShapeEvent,
};
// The client tick's types.
use mod_api::{ClientHost, ClientTickPostEvent};
// The suction particle's and the readout command's types, on their own line so the block above stays as it was.
use mod_api::{
    ClientParticleAddedEvent, Command, Flow, LoopContext, ParticleKey, ParticleOptions,
    RegisterCommandsEvent, RunModCommandEvent, Text,
};
// The config hooks' types, kept on their own short line so the block above stays as it was.
use mod_api::{ConfigKind, ConfigLoadingEvent, HostSide, RegisterConfigsEvent};
// The particle provider's types.
use mod_api::{ModParticle, ParticleProvider};

use crate::runtime::{
    Axis, Cell, Dir, EntityListConfig, NEEDED_SPEED, REENTRY_TICKS, Ride, TRAVELLER_TAG, World,
    centre, feet_cell, format_entity_list, may_pull, may_travel_with, parse_entity_list, plan,
    starts_ride, suction_particle, suction_step, sweep_due, travel_speed,
};

/// The mod's id, as the manifest and the config service name it.
const MOD_ID: &str = "create_hypertube";
/// The tube block's id.
const TUBE: &str = "create_hypertube:hypertube";
/// The entrance block's id.
const ENTRANCE: &str = "create_hypertube:hypertube_entrance";
/// The suction particle's id: the jar's own `ModParticles.SUCTION_PARTICLE`.
const SUCTION: &str = "create_hypertube:suction_particle";
/// The readout command and the permission level it needs: a harness aid
/// (the jar has no such command), because the client's particle census is
/// keyed by engine type and cannot name a mod's own particle.
const SUCTION_USAGE: &str = "create_hypertube particles";
const COMMAND_LEVEL: u8 = 2;
/// Suction particles the client has emitted since launch (accepted calls).
static SUCTION_EMITTED: AtomicU64 = AtomicU64::new(0);
/// A counter the emission cycles its random-looking offsets with: the client
/// has no writable level random (`level_random` answers None on a client of a
/// server), so the draws come from this sequence, not the level's.
static SUCTION_SEQUENCE: AtomicU64 = AtomicU64::new(0);
/// The suction particle's key, shared by every side of the session (a client
/// and its integrated server must agree on the slot).
static SUCTION_KEY: OnceLock<ParticleKey> = OnceLock::new();
/// Suction particles the client was about to create since launch: the
/// `client_particle_added` count for this mod's own type, the client half's
/// observable (the census cannot see a server-sent particle).
static SUCTION_SEEN: AtomicU64 = AtomicU64::new(0);
/// Every client particle creation counted, and the readout's context when the
/// suction count is zero.
static PARTICLES_SEEN: AtomicU64 = AtomicU64::new(0);
/// Readouts the command has answered since launch: each answer names its own,
/// so a reader never takes an earlier answer for this one.
static READOUTS: AtomicU64 = AtomicU64::new(0);
/// The last client tick's `[player x, y, z, camera x, y, z, live particles]`,
/// printed by the readout: a mouth that is not where the client is, a camera
/// far from it, or a particle engine that never holds a particle is what each
/// number tells apart when the suction count does not grow.
static CLIENT_AT: Mutex<[f64; 7]> = Mutex::new([f64::NAN; 7]);
/// The property the entrance's mouth points along.
const FACING: &str = "facing";
/// The server config file, relative to the game's `config/` folder: the jar's
/// NeoForge name for `ServerConfig`.
const CONFIG_FILE: &str = "create_hypertube-server.toml";

/// The six faces, in the order the tube's side reads and the jar's `getState` walks them.
const FACES: [Dir; 6] = [
    Dir::North,
    Dir::East,
    Dir::South,
    Dir::West,
    Dir::Up,
    Dir::Down,
];

/// The tube's four block-state properties.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct TubeState {
    north_south: bool,
    east_west: bool,
    up_down: bool,
    connected: bool,
}

/// The jar's `HypertubeBlock.getState`: one axis at a time, in the order north/south, east/west,
/// up/down, and `connected` only on a real arm. `sides` says whether a tube or an entrance stands
/// on each face, `[north, east, south, west, up, down]`.
fn tube_state(sides: [bool; 6]) -> TubeState {
    let [north, east, south, west, up, down] = sides;
    let north_south = north || south;
    let east_west = (east || west) && !north_south;
    let up_down = (up || down) && !north_south && !east_west;
    TubeState {
        north_south,
        east_west,
        up_down,
        connected: north_south || east_west || up_down,
    }
}

/// What one cell holds, from the block's identity, a tube's axis and an entrance's `facing`
/// property. A state without the property keeps the block's own default, north, as the jar's
/// `DEFAULT_FACING` does.
fn cell_of(tube: Option<Axis>, is_entrance: bool, facing: Option<&str>) -> Cell {
    if let Some(axis) = tube {
        Cell::Tube(axis)
    } else if is_entrance {
        Cell::Entrance(facing.and_then(Dir::from_name).unwrap_or(Dir::North))
    } else {
        Cell::Other
    }
}

/// One traveller's ride: the entity to move, and where along the run it is.
struct Rider {
    /// The traveller, whatever kind it is. A handle that stops resolving (the entity left,
    /// died or changed level) makes the next teleport refuse, which ends the ride.
    entity: EntityRef,
    ride: Ride,
}

/// What the port keeps between server ticks: the rides in progress, when each traveller's
/// last ride ended (the re-entry guard), its own tick count, and the entity-list config.
#[derive(Default)]
struct State {
    /// Keyed by entity UUID, as the jar's `travelDataMap` is: a player and a villager ride
    /// the same path through the same table.
    rides: BTreeMap<u128, Rider>,
    finished: BTreeMap<u128, i64>,
    now: i64,
    /// The entity-list config in force (`ServerConfig`'s entity keys), read when the world's
    /// server config loads.
    entity_list: EntityListConfig,
}

#[derive(Default)]
struct Mod {
    /// One `Mod` lives for the session (`#[mod_api::horizon_mod]` boxes a `Default`), so the ride
    /// table lives here rather than in a `static`.
    state: Mutex<State>,
}

impl Mod {
    fn state(&self) -> MutexGuard<'_, State> {
        self.state
            .lock()
            .unwrap_or_else(|poison| poison.into_inner())
    }
}

#[mod_api::horizon_mod]
impl Hooks for Mod {
    /// Attach the two shapes to the two carried blocks. Both are content blocks declared in this
    /// package's `data/create_hypertube/horizon/block/`, so their keys exist when mods register.
    fn register(&self, r: &mut dyn Registrar, _context: &RegistrationContext) {
        let tube = r.block_key(TUBE);
        let entrance = r.block_key(ENTRANCE);
        r.block_part(tube, TubeShape { tube, entrance });
        r.block_part(entrance, EntranceShape);
        // The suction particle's key: a custom sprite provider, resolved from
        // this package's `assets/create_hypertube/particles/suction_particle.json`.
        SUCTION_KEY.get_or_init(|| r.particle_key(SUCTION));
    }

    /// The suction particle's own tick: upstream's `SuctionParticle` accelerates
    /// toward the entrance and fades in and out over its life, which the pure
    /// [`runtime::suction_step`] decides. A provider is how a mod's particle type
    /// gets code; without one it only carries the sprite set's declared values.
    fn register_particle_providers(
        &self,
        _context: &RegistrationContext,
        event: &mut mod_api::RegisterParticleProvidersEvent<'_>,
    ) {
        event
            .providers
            .register(SUCTION.to_owned(), Arc::new(Suction));
    }

    /// Register the port's server config: the game writes the default text to
    /// `config/create_hypertube-server.toml` when the file is missing (the jar's
    /// `create_hypertube-server.toml`), once per world.
    fn register_configs(&self, _host: HostSide, event: &mut RegisterConfigsEvent<'_>) {
        let default = format_entity_list(&EntityListConfig::default());
        let config = mod_api::Config::new(MOD_ID, ConfigKind::Server, &default);
        event.configs.push(config.file(CONFIG_FILE));
    }

    /// The game read a config: ours it is `create_hypertube`, parse it. Every mod hears every
    /// config, so the id is checked; a `Server` config loads before each world.
    fn config_loading(&self, _host: HostSide, event: &mut ConfigLoadingEvent<'_>) {
        if event.config.mod_id == MOD_ID {
            self.state().entity_list = parse_entity_list(&event.config.text);
        }
    }

    /// `/create_hypertube particles`: how many suction particles the client has emitted and
    /// how many creations of the type it has seen. A harness readout (the jar has no such
    /// command): the client's particle census is keyed by engine type and cannot name a
    /// mod's own particle, so these two counters name it.
    fn register_commands(&self, _host: &mut dyn ServerHost, event: &mut RegisterCommandsEvent<'_>) {
        event
            .commands
            .push(Command::op(SUCTION_USAGE, COMMAND_LEVEL));
    }

    /// The suction readout's answer; anything else is another mod's command.
    fn run_mod_command(
        &self,
        host: &mut dyn ServerHost,
        event: &mut RunModCommandEvent<'_>,
    ) -> Flow {
        let literals: Vec<&str> = event.command.literals.iter().map(String::as_str).collect();
        if literals.as_slice() != ["create_hypertube", "particles"] {
            return Flow::Continue;
        }
        let n = READOUTS.fetch_add(1, Ordering::Relaxed) + 1;
        let emitted = SUCTION_EMITTED.load(Ordering::Relaxed);
        let seen = SUCTION_SEEN.load(Ordering::Relaxed);
        let all = PARTICLES_SEEN.load(Ordering::Relaxed);
        let [px, py, pz, cx, cy, cz, live] = *CLIENT_AT
            .lock()
            .unwrap_or_else(|poison| poison.into_inner());
        let _ = host.commands().feedback(Text::literal(format!(
            "create_hypertube n={n} emitted={emitted} seen={seen} all={all} at=[{px:.1},{py:.1},{pz:.1}] cam=[{cx:.1},{cy:.1},{cz:.1}] live={live:.0}"
        )));
        Flow::Cancel
    }

    /// Count this mod's own particle where the client is about to create it
    /// (after the distance and Particles-setting thinning): the client half's
    /// observable, since the particle census cannot see a server-sent one.
    /// Never cancels.
    fn client_particle_added(
        &self,
        _context: &dyn LoopContext,
        event: &mut ClientParticleAddedEvent<'_>,
    ) -> Flow {
        PARTICLES_SEEN.fetch_add(1, Ordering::Relaxed);
        if SUCTION_KEY.get() == Some(&event.options.ty) {
            SUCTION_SEEN.fetch_add(1, Ordering::Relaxed);
        }
        Flow::Continue
    }

    /// Once a client tick: the suction at an entrance whose mouth holds the local player.
    /// Upstream spawns it in the entrance's client tick; a content block has no block
    /// entity here, so the client tick owns it, and the particle is the client's own
    /// (`add_particle`), as upstream's is.
    fn client_tick_post(&self, host: &mut dyn ClientHost, _event: &mut ClientTickPostEvent) {
        let Some(key) = SUCTION_KEY.get().copied() else {
            return;
        };
        let Some(player) = host.local_player() else {
            return;
        };
        let Some(level) = player.level(host) else {
            return;
        };
        let Some(position) = player.entity().position(host) else {
            return;
        };
        let camera = host
            .camera()
            .map_or([f64::NAN; 3], |camera| camera.position);
        let live = host.particle_count();
        *CLIENT_AT
            .lock()
            .unwrap_or_else(|poison| poison.into_inner()) = [
            position[0],
            position[1],
            position[2],
            camera[0],
            camera[1],
            camera[2],
            f64::from(live),
        ];
        let (Some(tube), Some(entrance)) = (host.block_key(TUBE), host.block_key(ENTRANCE)) else {
            return;
        };
        let mouth = {
            let mut cells = Cells {
                host: &*host,
                level,
                tube,
                entrance,
            };
            entrance_at(feet_cell(position), &mut cells)
        };
        let Some((mouth, facing)) = mouth else {
            return;
        };
        // A golden-ratio walk over the emission count: stable, spread over the mouth's
        // face, and not the level's random (a client cannot write it back).
        let turn = SUCTION_SEQUENCE.fetch_add(1, Ordering::Relaxed) as f64;
        let draws = [
            (turn * 0.618_033_988_749_895).fract(),
            (turn * 0.381_966_011_250_105).fract(),
            0.5,
        ];
        let (start, motion) = suction_particle(centre(mouth), facing, draws[0], draws[1], draws[2]);
        if host.add_particle(&ParticleOptions::simple(key), start, motion) {
            SUCTION_EMITTED.fetch_add(1, Ordering::Relaxed);
        }
    }

    /// At the end of a running server tick: move every ride one tick along, then let the
    /// entrances pull in whoever stands in their mouth. The retired bundle did the same from
    /// this hook and only knew players; the jar's rule is every living kind the default
    /// blacklist allows, so the travellers are the server's players plus, on a sweep, the
    /// level's other living entities (a run belongs to no single block here, so no Part can
    /// be ticked instead).
    fn server_tick(&self, host: &mut dyn ServerHost, event: &mut ServerTickEvent<'_>) {
        match event.phase {
            ServerTickPhase::ServerTickEnd {
                world_running: true,
            } => {}
            _ => return,
        }
        let Some(tube) = host.block_key(TUBE) else {
            return;
        };
        let Some(entrance) = host.block_key(ENTRANCE) else {
            return;
        };
        let mut state = self.state();
        state.now += 1;
        let now = state.now;
        advance_rides(host, &mut state, now);
        // The guard only has to outlive its own ticks; a busy tube would otherwise keep one
        // entry per traveller that ever rode.
        state.finished.retain(|_, at| now - *at < REENTRY_TICKS);
        pull_travellers(host, &mut state, tube, entrance);
    }
}

/// Move every ride one tick along its path. A ride ends when the path is spent or the game
/// refuses the teleport (a stale handle: the traveller left, died, or changed level).
fn advance_rides(host: &mut dyn ServerHost, state: &mut State, now: i64) {
    let mut ended: Vec<u128> = Vec::new();
    for (uuid, rider) in state.rides.iter_mut() {
        rider.ride.advance();
        let going = !rider.ride.finished();
        let at = rider.ride.position();
        if !rider.entity.teleport_to(host, at, None) || !going {
            ended.push(*uuid);
        }
    }
    for uuid in ended {
        state.rides.remove(&uuid);
        state.finished.insert(uuid, now);
    }
}

/// Start a ride for every traveller standing in an entrance's mouth: the server's players
/// every tick, and — on a [`sweep_due`] tick — every other living entity in a player's
/// level. A content block cannot carry a block entity at this pin, so the entrance cannot
/// tick itself as the jar's does; the sweep is that tick, at a fixed cadence.
fn pull_travellers(
    host: &mut dyn ServerHost,
    state: &mut State,
    tube: BlockKey,
    entrance: BlockKey,
) {
    let players = host.players().server_players();
    let player_entities: Vec<EntityRef> = players.iter().map(|player| player.entity()).collect();
    let mut candidates: Vec<(EntityRef, LevelRef)> = Vec::with_capacity(players.len());
    for player in &players {
        if let Some(level) = player.level(host) {
            candidates.push((player.entity(), level));
        }
    }
    if sweep_due(state.now) {
        let mut levels: Vec<LevelRef> = Vec::new();
        for (_, level) in &candidates {
            if !levels.contains(level) {
                levels.push(*level);
            }
        }
        for level in levels {
            let Some(entities) = level.all_entities(host) else {
                continue;
            };
            for entity in entities {
                // The players are already candidates, and only a living entity rides.
                if player_entities.contains(&entity) || host.living(entity).is_none() {
                    continue;
                }
                candidates.push((entity, level));
            }
        }
    }
    for (entity, level) in candidates {
        let Some(uuid) = entity.uuid(host) else {
            continue;
        };
        if state.rides.contains_key(&uuid) {
            continue;
        }
        let kind = entity.kind(host).map_or(String::new(), |key| key.id(host));
        let spectator = entity.spectator(host).unwrap_or(false);
        let in_tag = entity_in_tag(host, &kind, TRAVELLER_TAG);
        if !may_travel_with(&state.entity_list, &kind, in_tag, spectator) {
            continue;
        }
        let sneaking = entity.is_shift_key_down(host).unwrap_or(false);
        if !may_pull(state.now, state.finished.get(&uuid).copied(), sneaking) {
            continue;
        }
        let Some(position) = entity.position(host) else {
            continue;
        };
        let feet = feet_cell(position);
        let run = {
            let mut cells = Cells {
                host: &*host,
                level,
                tube,
                entrance,
            };
            let Some((mouth, facing)) = entrance_at(feet, &mut cells) else {
                continue;
            };
            plan(mouth, facing, &mut cells)
        };
        let Some(run) = run else {
            continue;
        };
        state.rides.insert(
            uuid,
            Rider {
                entity,
                ride: Ride::start(position, &run, travel_speed(NEEDED_SPEED)),
            },
        );
    }
}

/// Whether an entity type is in `tag`, over the world's merged tags.
///
/// `ItemsHost::entity_type_in_tag` reads only the startup table (`MobData`), which a
/// mod package's own data pack never reaches (measured: the carried
/// `traveller_entities` tag was invisible to it); `KeysHost::registry_entry_in_tag` is
/// the `Holder.is(TagKey)` read over the current world's tags, pack data included.
fn entity_in_tag(host: &dyn ServerHost, kind: &str, tag: &str) -> bool {
    host.registry_entry("minecraft:entity_type", kind)
        .and_then(|entry| host.registry_entry_in_tag(&entry, tag))
        .unwrap_or(false)
}

/// The truth about one level's blocks, as a run walk reads them.
struct Cells<'a> {
    host: &'a dyn Host,
    level: LevelRef,
    tube: BlockKey,
    entrance: BlockKey,
}

impl World for Cells<'_> {
    fn cell(&mut self, pos: [i32; 3]) -> Cell {
        let Some(block) = self.level.block(self.host, pos) else {
            // An unloaded cell ends the run, as air does.
            return Cell::Other;
        };
        let is_entrance = block == self.entrance;
        let facing = if is_entrance {
            self.level.block_property(self.host, pos, FACING)
        } else {
            None
        };
        let tube = if block == self.tube {
            self.tube_axis(pos)
        } else {
            None
        };
        cell_of(tube, is_entrance, facing.as_deref())
    }
}

impl Cells<'_> {
    /// The tube's axis, read from its state's three booleans in the jar's precedence. A tube with
    /// no connection has none: a run cannot continue through it (a tube beside a run always has
    /// one, so this only refuses a lone tube).
    fn tube_axis(&self, pos: [i32; 3]) -> Option<Axis> {
        let flag =
            |key: &str| self.level.block_property(self.host, pos, key).as_deref() == Some("true");
        let north_south = flag("north_south");
        let east_west = !north_south && flag("east_west");
        let up_down = !north_south && !east_west && flag("up_down");
        Axis::from_state(north_south, east_west, up_down)
    }
}

/// The entrance whose mouth holds `feet`, with the face its tube runs along.
fn entrance_at(feet: [i32; 3], cells: &mut impl World) -> Option<([i32; 3], Dir)> {
    for dir in FACES {
        let neighbour = add(feet, dir.step());
        if let Cell::Entrance(facing) = cells.cell(neighbour)
            && starts_ride(feet, neighbour, facing)
        {
            return Some((neighbour, facing));
        }
    }
    None
}

/// The tube's own shape: a placed tube takes its axis from the blocks beside it, and a neighbour
/// that changes leaves it on one axis fewer or more (the jar's `getState` over vanilla's
/// `getStateForPlacement` and `updateShape`).
struct TubeShape {
    tube: BlockKey,
    entrance: BlockKey,
}

impl TubeShape {
    /// Whether a state is one the run continues through: a tube or an entrance.
    fn is_run(&self, state: BlockState) -> bool {
        state.block() == self.tube || state.block() == self.entrance
    }

    /// The tube's own state for the six faces around `pos`, with `changed` (whose new state is
    /// `neighbour`) substituted for one of them.
    fn shape(
        &self,
        level: &dyn LevelHost,
        pos: [i32; 3],
        state: BlockState,
        changed: Option<(Dir, BlockState)>,
    ) -> Option<BlockState> {
        let mut sides = [false; 6];
        for (index, dir) in FACES.into_iter().enumerate() {
            sides[index] = match changed {
                Some((at, neighbour)) if at == dir => self.is_run(neighbour),
                _ => level
                    .block_state(add(pos, dir.step()))
                    .is_some_and(|there| self.is_run(there)),
            };
        }
        let shape = tube_state(sides);
        let mut shaped = state;
        for (key, value) in [
            ("north_south", shape.north_south),
            ("east_west", shape.east_west),
            ("up_down", shape.up_down),
            ("connected", shape.connected),
        ] {
            shaped =
                level.state_with_property(shaped, key, if value { "true" } else { "false" })?;
        }
        Some(shaped)
    }
}

#[mod_api::horizon_part]
impl BlockPart for TubeShape {
    /// `HypertubeBlock.getStateForPlacement`: the tube joins whatever tube or entrance stands
    /// beside the cell it goes into.
    fn state_for_placement(
        &self,
        level: &dyn LevelHost,
        event: &mut StateForPlacementEvent<'_>,
    ) -> Option<Option<BlockState>> {
        let pos = xyz(event.context.pos);
        Some(Some(self.shape(level, pos, event.state, None)?))
    }

    /// `HypertubeBlock.neighborChanged` as vanilla expresses it: the state the tube takes now that
    /// its neighbour on `event.direction` is `event.neighbour`. Answering only when it differs
    /// keeps a neighbour update from writing the same state back.
    fn update_shape(
        &self,
        level: &mut dyn LevelTicksHost,
        event: &mut UpdateShapeEvent,
    ) -> Option<BlockState> {
        let pos = xyz(event.pos);
        let changed = (direction(event.direction), event.neighbour);
        let shaped = self.shape(level, pos, event.state, Some(changed))?;
        (shaped != event.state).then_some(shaped)
    }
}

/// The entrance's own shape: a placed entrance takes the face its placer looks along
/// (`HyperEntranceBlock.getStateForPlacement`).
struct EntranceShape;

#[mod_api::horizon_part]
impl BlockPart for EntranceShape {
    fn state_for_placement(
        &self,
        level: &dyn LevelHost,
        event: &mut StateForPlacementEvent<'_>,
    ) -> Option<Option<BlockState>> {
        let looked = Dir::from_look(event.context.yaw, event.context.pitch);
        let state = level.state_with_property(event.state, FACING, looked.name())?;
        Some(Some(state))
    }
}

/// The suction particle's motion: the jar's `SuctionParticle.tick`, as the pure
/// [`runtime::suction_step`] decides it (accelerating along the spawn velocity,
/// fading in to a half and out again).
struct Suction;

impl ParticleProvider for Suction {
    fn tick(&self, particle: &mut ModParticle) {
        let (delta, alpha) = suction_step(particle.age, particle.lifetime, particle.velocity);
        for (at, by) in particle.position.iter_mut().zip(delta) {
            *at += by;
        }
        particle.rgba[3] = alpha;
    }
}

/// The `mod_api` face for one of the runtime's own.
fn direction(face: mod_api::Direction) -> Dir {
    match face {
        mod_api::Direction::North => Dir::North,
        mod_api::Direction::East => Dir::East,
        mod_api::Direction::South => Dir::South,
        mod_api::Direction::West => Dir::West,
        mod_api::Direction::Up => Dir::Up,
        mod_api::Direction::Down => Dir::Down,
    }
}

fn xyz(pos: BlockPos) -> [i32; 3] {
    [pos.x, pos.y, pos.z]
}

fn add([x, y, z]: [i32; 3], [dx, dy, dz]: [i32; 3]) -> [i32; 3] {
    [x + dx, y + dy, z + dz]
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Which faces hold a tube or an entrance, `[north, east, south, west, up, down]`.
    fn sides(north: bool, east: bool, south: bool, west: bool, up: bool, down: bool) -> [bool; 6] {
        [north, east, south, west, up, down]
    }

    #[test]
    fn the_first_axis_with_a_neighbour_wins() {
        let lone = tube_state(sides(false, false, false, false, false, false));
        assert!(!lone.north_south && !lone.east_west && !lone.up_down && !lone.connected);

        let ns = tube_state(sides(true, false, false, false, false, false));
        assert!(ns.north_south && !ns.east_west && !ns.up_down && ns.connected);

        // north/south outranks east/west (west here) and up/down.
        let ns_wins = tube_state(sides(true, false, false, true, true, false));
        assert!(ns_wins.north_south && !ns_wins.east_west && !ns_wins.up_down && ns_wins.connected);
        // east/west outranks up/down.
        let ew_wins = tube_state(sides(false, true, false, false, true, false));
        assert!(!ew_wins.north_south && ew_wins.east_west && !ew_wins.up_down && ew_wins.connected);
        let ud = tube_state(sides(false, false, false, false, false, true));
        assert!(!ud.north_south && !ud.east_west && ud.up_down && ud.connected);
        // Both arms of one axis are one axis.
        let ns_both = tube_state(sides(true, false, true, false, false, false));
        assert!(ns_both.north_south && ns_both.connected);
    }

    #[test]
    fn a_cell_is_read_by_its_id_and_its_facing() {
        let corner = cell_of(Some(Axis::NorthSouth), false, None);
        assert_eq!(corner, Cell::Tube(Axis::NorthSouth));
        let east = cell_of(None, true, Some("east"));
        assert_eq!(east, Cell::Entrance(Dir::East));
        // A state without the property keeps the block's own default, north.
        let default = cell_of(None, true, None);
        assert_eq!(default, Cell::Entrance(Dir::North));
        assert_eq!(cell_of(None, false, None), Cell::Other);
        assert_eq!(cell_of(None, false, Some("up")), Cell::Other);
    }

    #[test]
    fn every_face_round_trips() {
        for dir in FACES {
            assert_eq!(direction(face_of(dir)), dir, "{dir:?}");
            assert_eq!(direction(face_of(dir.opposite())), dir.opposite());
        }
    }

    /// The `mod_api` face of one of the runtime's, for the round-trip above.
    fn face_of(dir: Dir) -> mod_api::Direction {
        match dir {
            Dir::North => mod_api::Direction::North,
            Dir::East => mod_api::Direction::East,
            Dir::South => mod_api::Direction::South,
            Dir::West => mod_api::Direction::West,
            Dir::Up => mod_api::Direction::Up,
            Dir::Down => mod_api::Direction::Down,
        }
    }
}
