// Create: Hypertube — the straight-run travel rules (standalone crate lib,
// injected as `crate::game::create_hypertube`). No game access lives here.
//
// Every rule and number below was read from the jar's upstream source
// (PedroRok/CreateHypertubes, `c3b74f52`, Apache-2.0) and is recorded in
// FINDINGS.md:
//
// * `TravelConstants.java:42` — `NEEDED_SPEED = 16` rpm is the least kinetic
//   speed at which an entrance opens and pulls;
// * `TubeUtils.java:160-163` — `travel_speed(rpm) = 0.4333 * min(1, rpm/16) +
//   rpm/240` blocks a tick, so 0.5 blocks a tick at the minimum;
// * `TravelManager.java:82-88` — a run of fewer than three path points is too
//   short to travel;
// * `TravelPathData.java:39-63` — the path is the entrance centre, then each
//   connected cell centre along one axis, with points nearer than sqrt(0.8)
//   dropped;
// * `TravelManager.java:168-200` — the traveller leaves 1.5 blocks past a far
//   entrance's centre, half a block past a plain tube's;
// * `parent/TravelInteractTubeBlockEntity.java:117-127` — the entity is pulled
//   from the cell *behind* the mouth (`pos + opposite(FACING)`);
// * `TravelManager.java:62-79,151-159` — a 2,000 ms re-entry guard after a
//   travel ends;
// * `ServerConfig.java` — `entityListMode` (default `BLACKLIST`) picks who may
//   travel: `TAG_ONLY` reads only `traveller_entities`, `WHITELIST` only its
//   own list, `BLACKLIST` refuses its list, `TAG_WITH_BLACKLIST` takes the tag
//   minus the blacklist; the defaults are the jar's;
// * `TravelManager.java:63` — a spectator never travels;
// * `HyperEntranceBlockEntity.tick` — a traveller holding sneak is not pulled.

/// The least kinetic speed that opens an entrance (`NEEDED_SPEED`); a slice
/// with no kinetic network rides at `travel_speed(NEEDED_SPEED)`, 0.5 blocks a
/// tick to the jar's own precision.
pub const NEEDED_SPEED: f32 = 16.0;
/// A run shorter than this many path points does not travel.
pub const MIN_POINTS: usize = 3;
/// How far past a far entrance's centre the traveller leaves it.
pub const EXIT_PAST_ENTRANCE: f64 = 1.5;
/// How far past a plain tube's centre the traveller leaves it.
pub const EXIT_PAST_TUBE: f64 = 0.5;
/// A start this close to the first point adds no segment of its own, so a
/// traveller already in the mouth leaves forwards rather than backwards.
pub const NEAR_POINT_SQ: f64 = 0.8;
/// Server ticks the entrance stays shut after a travel ends (2,000 ms).
pub const REENTRY_TICKS: i64 = 40;

/// The jar's travel speed for a tube network's kinetic speed, blocks a tick.
pub fn travel_speed(rpm: f32) -> f64 {
    let rpm = f64::from(if rpm.is_finite() { rpm } else { 0.0 }).max(0.0);
    0.4333 * (rpm / f64::from(NEEDED_SPEED)).min(1.0) + rpm / 240.0
}

/// Server ticks between two searches of a level's entity list for travellers that are not
/// players.
pub const ENTITY_SWEEP_TICKS: i64 = 10;

/// Whether an entrance may pull a traveller this tick: past the re-entry guard and not
/// holding sneak (`HyperEntranceBlockEntity`'s `isShiftKeyDown` refusal; its `LOCKED` state
/// is not carried, so sneak always refuses).
pub fn may_pull(now: i64, last_finished: Option<i64>, sneaking: bool) -> bool {
    !sneaking && may_enter(now, last_finished)
}

/// Whether the entity sweep is due at tick `now`, which starts at 1.
pub fn sweep_due(now: i64) -> bool {
    now > 0 && now % ENTITY_SWEEP_TICKS == 0
}

/// The block cell an entity's feet position stands in (`Entity.blockPosition`).
pub fn feet_cell(pos: [f64; 3]) -> [i32; 3] {
    [
        pos[0].floor() as i32,
        pos[1].floor() as i32,
        pos[2].floor() as i32,
    ]
}

/// The `traveller_entities` entity-type tag (`TravelConstants.TRAVELLER_ENTITIES`):
/// the jar's non-blacklist entity-list modes read it.
pub const TRAVELLER_TAG: &str = "create_hypertube:traveller_entities";

/// The jar's entity-list modes (`ServerConfig.EntityListMode`): which list decides
/// whether a living entity may travel.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum EntityListMode {
    /// Only entities in `traveller_entities`.
    TagOnly,
    /// Only entities in the whitelist; the tag is ignored.
    Whitelist,
    /// Every entity but the blacklist's.
    Blacklist,
    /// Entities in `traveller_entities` and not in the blacklist.
    TagWithBlacklist,
}

/// The four entity-list modes, in the jar's enum order.
const MODES: [EntityListMode; 4] = [
    EntityListMode::TagOnly,
    EntityListMode::Whitelist,
    EntityListMode::Blacklist,
    EntityListMode::TagWithBlacklist,
];

impl EntityListMode {
    /// The mode's name, as the config file spells it.
    pub fn name(self) -> &'static str {
        match self {
            EntityListMode::TagOnly => "TAG_ONLY",
            EntityListMode::Whitelist => "WHITELIST",
            EntityListMode::Blacklist => "BLACKLIST",
            EntityListMode::TagWithBlacklist => "TAG_WITH_BLACKLIST",
        }
    }

    /// The mode a config value names, in any case; `None` for anything else.
    pub fn from_name(name: &str) -> Option<EntityListMode> {
        let name = name.trim();
        MODES
            .iter()
            .copied()
            .find(|mode| mode.name().eq_ignore_ascii_case(name))
    }
}

/// The entity-list half of the jar's `ServerConfig`, with its defaults.
#[derive(Clone, Debug, PartialEq)]
pub struct EntityListConfig {
    /// Which list decides.
    pub mode: EntityListMode,
    /// The kinds `WHITELIST` lets ride.
    pub whitelist: Vec<String>,
    /// The kinds `BLACKLIST` and `TAG_WITH_BLACKLIST` refuse.
    pub blacklist: Vec<String>,
}

impl Default for EntityListConfig {
    fn default() -> Self {
        EntityListConfig {
            mode: EntityListMode::Blacklist,
            whitelist: own(&[
                "minecraft:player",
                "minecraft:villager",
                "minecraft:wandering_trader",
                "create:package",
            ]),
            blacklist: own(&["minecraft:wither", "minecraft:ender_dragon"]),
        }
    }
}

/// A list of registry ids as owned strings.
fn own(names: &[&str]) -> Vec<String> {
    names.iter().copied().map(str::to_owned).collect()
}

/// Whether a living entity of `kind` may travel under `config`, given whether it
/// is in [`TRAVELLER_TAG`]: the jar's `ServerConfig.canEntityTravel` switch. A
/// spectator never travels.
pub fn may_travel_with(
    config: &EntityListConfig,
    kind: &str,
    in_tag: bool,
    spectator: bool,
) -> bool {
    if spectator {
        return false;
    }
    let listed = |list: &[String]| list.iter().any(|entry| entry.as_str() == kind);
    match config.mode {
        EntityListMode::TagOnly => in_tag,
        EntityListMode::Whitelist => listed(&config.whitelist),
        EntityListMode::Blacklist => !listed(&config.blacklist),
        EntityListMode::TagWithBlacklist => in_tag && !listed(&config.blacklist),
    }
}

/// The config text written when the file is absent, in the jar's key names.
pub fn format_entity_list(config: &EntityListConfig) -> String {
    format!(
        "# Create: Hypertube (Horizon port) server config: who may travel.\n\
         # TAG_ONLY: only entities in {TRAVELLER_TAG}.\n\
         # WHITELIST: only entities in entityWhitelist (the tag is ignored).\n\
         # BLACKLIST: every entity except entityBlacklist.\n\
         # TAG_WITH_BLACKLIST: entities in the tag, except entityBlacklist.\n\
         entityListMode = \"{}\"\n\
         # Entities that CAN travel in WHITELIST mode.\n\
         entityWhitelist = [{}]\n\
         # Entities that CANNOT travel in BLACKLIST and TAG_WITH_BLACKLIST modes.\n\
         entityBlacklist = [{}]\n",
        config.mode.name(),
        quoted(&config.whitelist),
        quoted(&config.blacklist),
    )
}

/// A list of registry ids as the config writes it: `"a", "b"`.
fn quoted(names: &[String]) -> String {
    names
        .iter()
        .map(|name| format!("\"{name}\""))
        .collect::<Vec<_>>()
        .join(", ")
}

/// The entity-list config in `text` (TOML by convention): the jar's three keys,
/// each keeping its default when absent or unreadable.
pub fn parse_entity_list(text: &str) -> EntityListConfig {
    let mut config = EntityListConfig::default();
    for line in text.lines() {
        let line = line.split('#').next().unwrap_or_default().trim();
        let Some((key, value)) = line.split_once('=') else {
            continue;
        };
        match key.trim() {
            "entityListMode" => {
                // The TOML value is quoted: `entityListMode = "WHITELIST"`.
                if let Some(mode) = EntityListMode::from_name(value.trim().trim_matches('"')) {
                    config.mode = mode;
                }
            }
            "entityWhitelist" => {
                if let Some(list) = parse_list(value) {
                    config.whitelist = list;
                }
            }
            "entityBlacklist" => {
                if let Some(list) = parse_list(value) {
                    config.blacklist = list;
                }
            }
            _ => {}
        }
    }
    config
}

/// A TOML-ish list of quoted ids: `["a", "b"]`. `None` when it is not one.
fn parse_list(value: &str) -> Option<Vec<String>> {
    let inner = value.trim().strip_prefix('[')?.strip_suffix(']')?;
    let mut names = Vec::new();
    for part in inner.split(',') {
        let part = part.trim();
        if part.is_empty() {
            continue;
        }
        names.push(unquote(part)?.to_owned());
    }
    Some(names)
}

/// `text` without the quotes a TOML string has round it, if it has them.
fn unquote(text: &str) -> Option<&str> {
    if let Some(inner) = text.strip_prefix('"') {
        return inner.strip_suffix('"');
    }
    let inner = text.strip_prefix('\'')?;
    inner.strip_suffix('\'')
}

/// One of the six faces a tube runs along, named as a block state names it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Dir {
    North,
    East,
    South,
    West,
    Up,
    Down,
}

impl Dir {
    /// The state value's name, as vanilla's `Direction.getSerializedName`.
    pub fn name(self) -> &'static str {
        match self {
            Dir::North => "north",
            Dir::East => "east",
            Dir::South => "south",
            Dir::West => "west",
            Dir::Up => "up",
            Dir::Down => "down",
        }
    }

    /// The direction a state value names; `None` for anything else.
    pub fn from_name(name: &str) -> Option<Dir> {
        match name {
            "north" => Some(Dir::North),
            "east" => Some(Dir::East),
            "south" => Some(Dir::South),
            "west" => Some(Dir::West),
            "up" => Some(Dir::Up),
            "down" => Some(Dir::Down),
            _ => None,
        }
    }

    /// One block along this direction, as vanilla places it (north is -Z).
    pub fn step(self) -> [i32; 3] {
        match self {
            Dir::North => [0, 0, -1],
            Dir::East => [1, 0, 0],
            Dir::South => [0, 0, 1],
            Dir::West => [-1, 0, 0],
            Dir::Up => [0, 1, 0],
            Dir::Down => [0, -1, 0],
        }
    }

    /// One block along this direction, as a position offset.
    pub fn offset(self) -> [f64; 3] {
        let [x, y, z] = self.step();
        [f64::from(x), f64::from(y), f64::from(z)]
    }

    /// The face facing this one.
    pub fn opposite(self) -> Dir {
        match self {
            Dir::North => Dir::South,
            Dir::East => Dir::West,
            Dir::South => Dir::North,
            Dir::West => Dir::East,
            Dir::Up => Dir::Down,
            Dir::Down => Dir::Up,
        }
    }

    /// The side the tube runs along for this face: `north_south`, `east_west` or
    /// `up_down`, as the jar's block state names its three axis booleans.
    pub fn axis(self) -> &'static str {
        match self {
            Dir::North | Dir::South => "north_south",
            Dir::East | Dir::West => "east_west",
            Dir::Up | Dir::Down => "up_down",
        }
    }

    /// The face a player placing a block looks along: yaw in degrees picks the
    /// horizontal face (`Direction.fromYRot`), looking beyond 45 degrees up or
    /// down picks `Up`/`Down` (`HyperEntranceBlock.getStateForPlacement`).
    pub fn from_look(yaw: f32, pitch: f32) -> Dir {
        if pitch < -45.0 {
            return Dir::Up;
        }
        if pitch > 45.0 {
            return Dir::Down;
        }
        // Vanilla's `ROTATION_BY_CLOCKWISE_ORDER`: 0 = south, 90 = west.
        match ((yaw / 90.0 + 0.5).floor() as i64).rem_euclid(4) {
            0 => Dir::South,
            1 => Dir::West,
            2 => Dir::North,
            _ => Dir::East,
        }
    }
}

/// One of the three axes a tube runs along, as its block state names it: the
/// `north_south`/`east_west`/`up_down` booleans, only one of which the jar's
/// `HypertubeBlock.getState` keeps true (`north_south` first, then `east_west`,
/// then `up_down`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Axis {
    NorthSouth,
    EastWest,
    UpDown,
}

impl Axis {
    /// The two faces of this axis, in the order the jar's `getConnectedFaces`
    /// lists them (north, south; east, west; up, down): a run takes the first
    /// one that continues it.
    pub fn faces(self) -> [Dir; 2] {
        match self {
            Axis::NorthSouth => [Dir::North, Dir::South],
            Axis::EastWest => [Dir::East, Dir::West],
            Axis::UpDown => [Dir::Up, Dir::Down],
        }
    }

    /// The axis a tube's three state booleans name, or `None` for a tube with no
    /// connection (`connected = false`): the jar's precedence.
    pub fn from_state(north_south: bool, east_west: bool, up_down: bool) -> Option<Axis> {
        if north_south {
            Some(Axis::NorthSouth)
        } else if east_west {
            Some(Axis::EastWest)
        } else if up_down {
            Some(Axis::UpDown)
        } else {
            None
        }
    }
}

/// What the world holds at one cell, as the run walk needs it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Cell {
    /// A `create_hypertube:hypertube` block and the axis its state names.
    Tube(Axis),
    /// A `create_hypertube:hypertube_entrance` block, and the face it points.
    Entrance(Dir),
    /// Anything else, the air included: the run stops before it.
    Other,
}

/// The blocks a run walk reads. `None` from a read means "not loaded".
pub trait World {
    /// The cell at `pos`.
    fn cell(&mut self, pos: [i32; 3]) -> Cell;
}

/// A run of tubes from an entrance to where it ends.
#[derive(Clone, Debug, PartialEq)]
pub struct Run {
    /// Block centres from the entrance outwards, the far entrance included.
    pub points: Vec<[f64; 3]>,
    /// Where the traveller leaves the tube.
    pub exit: [f64; 3],
    /// The entrance block the run was walked from.
    pub entrance: [i32; 3],
    /// Whether the run ends at a second entrance rather than at a bare tube.
    pub ends_at_entrance: bool,
}

/// The centre of a block cell, as `BlockPos.getCenter`.
pub fn centre([x, y, z]: [i32; 3]) -> [f64; 3] {
    [f64::from(x) + 0.5, f64::from(y) + 0.5, f64::from(z) + 0.5]
}

/// Walk the run of tubes from `entrance` along the tubes' own connections.
///
/// A tube is followed along the axis its state names, taking the first face
/// that holds another run cell and was not visited yet (the jar's
/// `TravelPathData` loop over `getConnectedFaces`), so a corner turns the run
/// where the state names the new axis and a bare tube ends it.
///
/// `None` when the run is shorter than [`MIN_POINTS`], as the jar refuses a
/// too-short run.
pub fn plan(entrance: [i32; 3], facing: Dir, world: &mut impl World) -> Option<Run> {
    let mut points = vec![centre(entrance)];
    let mut visited = vec![entrance];
    let mut cell = add(entrance, facing.step());
    let mut direction = facing;
    let mut last_tube = None;
    let mut ends_at_entrance = false;
    let mut exit = None;
    loop {
        match world.cell(cell) {
            Cell::Tube(axis) => {
                points.push(centre(cell));
                visited.push(cell);
                last_tube = Some(cell);
                let next = axis.faces().into_iter().find_map(|dir| {
                    let next = add(cell, dir.step());
                    if visited.contains(&next) {
                        return None;
                    }
                    match world.cell(next) {
                        Cell::Tube(_) | Cell::Entrance(_) => Some((next, dir)),
                        Cell::Other => None,
                    }
                });
                let Some((next, dir)) = next else { break };
                cell = next;
                direction = dir;
            }
            Cell::Entrance(_) if last_tube.is_some() => {
                points.push(centre(cell));
                ends_at_entrance = true;
                exit = Some(addf(
                    centre(cell),
                    scale(direction.offset(), EXIT_PAST_ENTRANCE),
                ));
                break;
            }
            _ => break,
        }
    }
    if points.len() < MIN_POINTS {
        return None;
    }
    let exit = exit.unwrap_or_else(|| {
        let last = last_tube.unwrap_or(entrance);
        addf(centre(last), scale(direction.offset(), EXIT_PAST_TUBE))
    });
    Some(Run {
        points,
        exit,
        entrance,
        ends_at_entrance,
    })
}

/// The cell an entrance pulls a traveller from: the one behind its mouth.
pub fn entry_cell(entrance: [i32; 3], facing: Dir) -> [i32; 3] {
    add(entrance, facing.opposite().step())
}

/// Whether a traveller standing in `cell` is in `entrance`'s mouth.
pub fn starts_ride(cell: [i32; 3], entrance: [i32; 3], facing: Dir) -> bool {
    entry_cell(entrance, facing) == cell
}

/// Whether an entrance may pull a traveller at server tick `now`, given when
/// the last travel ended (`None` for one that never has).
pub fn may_enter(now: i64, last_finished: Option<i64>) -> bool {
    last_finished.is_none_or(|finished| now - finished >= REENTRY_TICKS)
}

/// One traveller's ride along a run.
#[derive(Clone, Debug, PartialEq)]
pub struct Ride {
    points: Vec<[f64; 3]>,
    segment: usize,
    travelled: f64,
    speed: f64,
    finished: bool,
}

impl Ride {
    /// Start a ride at `from` (where the traveller stands) along `run`, moving
    /// `speed` blocks a tick.
    ///
    /// The path is the traveller's own position, then the run's points, then the
    /// exit: a straight run's points are a block apart, so the jar's near-point
    /// cleanup (which exists for curve points) never drops one here. A start on
    /// the mouth's own centre adds no segment, as the jar's `currentStart` does.
    pub fn start(from: [f64; 3], run: &Run, speed: f64) -> Ride {
        let mut points = vec![from];
        if distance_sq(from, run.points[0]) >= NEAR_POINT_SQ {
            points.extend(run.points.iter().copied());
        } else {
            points.extend(run.points.iter().skip(1).copied());
        }
        points.push(run.exit);
        let speed = if speed.is_finite() {
            speed.max(0.0)
        } else {
            0.0
        };
        Ride {
            finished: points.len() < 2 || speed <= 0.0,
            points,
            segment: 0,
            travelled: 0.0,
            speed,
        }
    }

    /// The traveller's position now, along the path's polyline.
    pub fn position(&self) -> [f64; 3] {
        let Some(start) = self.points.get(self.segment) else {
            return [0.0; 3];
        };
        let Some(end) = self.points.get(self.segment + 1) else {
            return *start;
        };
        let length = distance(*start, *end);
        if length <= f64::EPSILON {
            return *end;
        }
        let t = (self.travelled / length).clamp(0.0, 1.0);
        [
            start[0] + (end[0] - start[0]) * t,
            start[1] + (end[1] - start[1]) * t,
            start[2] + (end[2] - start[2]) * t,
        ]
    }

    /// Move one tick along the path. False once the ride has finished (and on
    /// every later call), true while it is still going.
    pub fn advance(&mut self) -> bool {
        if self.finished {
            return false;
        }
        let mut remaining = self.speed;
        while remaining > 0.0 && self.segment + 1 < self.points.len() {
            let start = self.points[self.segment];
            let end = self.points[self.segment + 1];
            let length = distance(start, end);
            let left = length - self.travelled;
            if remaining < left {
                self.travelled += remaining;
                remaining = 0.0;
            } else {
                remaining -= left.max(0.0);
                self.segment += 1;
                self.travelled = 0.0;
            }
        }
        if self.segment + 1 >= self.points.len() {
            self.finished = true;
        }
        !self.finished
    }

    /// Whether the traveller has reached the run's end.
    pub fn finished(&self) -> bool {
        self.finished
    }
}

fn add([x, y, z]: [i32; 3], [dx, dy, dz]: [i32; 3]) -> [i32; 3] {
    [x + dx, y + dy, z + dz]
}

fn addf([x, y, z]: [f64; 3], [dx, dy, dz]: [f64; 3]) -> [f64; 3] {
    [x + dx, y + dy, z + dz]
}

fn scale([x, y, z]: [f64; 3], by: f64) -> [f64; 3] {
    [x * by, y * by, z * by]
}

fn sub([x, y, z]: [f64; 3], [dx, dy, dz]: [f64; 3]) -> [f64; 3] {
    [x - dx, y - dy, z - dz]
}

/// The cross product, as `Vec3.cross`.
fn cross([ax, ay, az]: [f64; 3], [bx, by, bz]: [f64; 3]) -> [f64; 3] {
    [ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx]
}

/// A unit vector in the same direction, as `Vec3.normalize` (zero stays zero).
fn normalize(v: [f64; 3]) -> [f64; 3] {
    let length = distance(v, [0.0; 3]);
    if length <= f64::EPSILON {
        [0.0; 3]
    } else {
        scale(v, 1.0 / length)
    }
}

fn distance(a: [f64; 3], b: [f64; 3]) -> f64 {
    distance_sq(a, b).sqrt()
}

fn distance_sq(a: [f64; 3], b: [f64; 3]) -> f64 {
    let dx = a[0] - b[0];
    let dy = a[1] - b[1];
    let dz = a[2] - b[2];
    dx * dx + dy * dy + dz * dz
}

/// Where one suction particle starts and how fast it leaves, from the entrance's
/// centre, the face the mouth points and three draws in `[0, 1)` (two doubles,
/// then a float, as the jar's `spawnSuctionParticle` takes them):
/// `TravelInteractTubeBlockEntity.spawnSuctionParticle`.
///
/// The particle starts on the mouth's outside, one to two blocks from the
/// centre plus a random offset across the mouth's face (half a block each way),
/// and flies back toward the centre at 0.05 blocks a tick.
pub fn suction_particle(
    centre: [f64; 3],
    facing: Dir,
    offset_a: f64,
    offset_b: f64,
    depth: f64,
) -> ([f64; 3], [f64; 3]) {
    // The particle lives on the mouth's outside: the jar takes the face
    // opposite the entrance's own and works in that face's plane.
    let out = facing.opposite();
    let normal = out.offset();
    // `face.getAxis()`: X faces get the Y axis first, Y and Z faces the X one.
    let tangent_a = match out {
        Dir::East | Dir::West => [0.0, 1.0, 0.0],
        Dir::North | Dir::South | Dir::Up | Dir::Down => [1.0, 0.0, 0.0],
    };
    let tangent_b = normalize(cross(normal, tangent_a));
    // The jar's spread: half a block each way on both tangents.
    let spread = 0.5;
    let start = addf(
        addf(centre, scale(normal, 1.0 + depth)),
        addf(
            scale(tangent_a, (offset_a - 0.5) * 2.0 * spread),
            scale(tangent_b, (offset_b - 0.5) * 2.0 * spread),
        ),
    );
    // Back toward the entrance, slowly: the particle's own tick accelerates it.
    (start, scale(normalize(sub(centre, start)), 0.05))
}

/// One tick of a suction particle: how far it moves along its initial velocity
/// and how opaque it is, from its age and lifetime (`SuctionParticle.tick`).
///
/// The velocity grows with the square of the progress through the lifetime
/// (`ACCELERATION_FACTOR = 5`), and the opacity rises to a half and falls back,
/// scaled to a third at most.
pub fn suction_step(age: i32, lifetime: i32, velocity: [f64; 3]) -> ([f64; 3], f32) {
    let progress = f64::from(age) / f64::from(lifetime.max(1));
    let multiplier = 5.0 * progress * progress;
    let fade = if progress < 0.5 {
        progress
    } else {
        0.5 - (progress - 0.5)
    };
    (scale(velocity, multiplier), (fade / 1.5).max(0.0) as f32)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A straight line of cells: `cells` maps a position to what it holds.
    struct Row {
        cells: Vec<([i32; 3], Cell)>,
    }

    impl Row {
        fn new(cells: Vec<([i32; 3], Cell)>) -> Row {
            Row { cells }
        }
    }

    impl World for Row {
        fn cell(&mut self, pos: [i32; 3]) -> Cell {
            self.cells
                .iter()
                .find(|(at, _)| *at == pos)
                .map_or(Cell::Other, |(_, cell)| *cell)
        }
    }

    /// The speed the glue rides at: the jar's own number at the minimum speed.
    const SPEED: f64 = 0.5;

    fn tubes(from_x: i32, count: i32) -> Vec<([i32; 3], Cell)> {
        (from_x..from_x + count)
            .map(|x| ([x, 5, 0], Cell::Tube(Axis::EastWest)))
            .collect()
    }

    #[test]
    fn speed_is_the_jars_curve() {
        assert!((travel_speed(NEEDED_SPEED) - 0.5).abs() < 1e-4);
        assert!((travel_speed(32.0) - 0.5667).abs() < 1e-3);
        // The jar's 0.4333 constant leaves 256 rpm at 1.49997, not exactly 1.5.
        assert!((travel_speed(256.0) - 1.5).abs() < 1e-3);
        assert!((travel_speed(8.0) - 0.25).abs() < 1e-3);
        // Below the minimum, an entrance never opens: the curve still answers.
        assert!(travel_speed(0.0) < 1e-6);
        assert_eq!(travel_speed(f32::NAN), 0.0);
    }

    #[test]
    fn dir_names_round_trip() {
        for dir in [
            Dir::North,
            Dir::East,
            Dir::South,
            Dir::West,
            Dir::Up,
            Dir::Down,
        ] {
            assert_eq!(Dir::from_name(dir.name()), Some(dir));
            assert_eq!(Dir::from_name(dir.name()).unwrap().step(), dir.step());
            assert_eq!(dir.opposite().opposite(), dir);
        }
        assert_eq!(Dir::from_name("northeast"), None);
    }

    #[test]
    fn placement_facing_follows_the_look() {
        // Yaw 0 looks south (+Z); 90 west; 180 north; 270 east.
        assert_eq!(Dir::from_look(0.0, 0.0), Dir::South);
        assert_eq!(Dir::from_look(90.0, 0.0), Dir::West);
        assert_eq!(Dir::from_look(-90.0, 0.0), Dir::East);
        assert_eq!(Dir::from_look(180.0, 0.0), Dir::North);
        assert_eq!(Dir::from_look(-180.0, 0.0), Dir::North);
        assert_eq!(Dir::from_look(0.0, -60.0), Dir::Up);
        assert_eq!(Dir::from_look(0.0, 60.0), Dir::Down);
        // 22.5 degrees rounds to south, 67.5 to west.
        assert_eq!(Dir::from_look(22.5, 0.0), Dir::South);
        assert_eq!(Dir::from_look(67.5, 0.0), Dir::West);
    }

    #[test]
    fn a_run_of_tubes_ends_at_the_last_tube() {
        let entrance = [-1, 5, 0];
        let mut world = Row::new(tubes(0, 4));
        let run = plan(entrance, Dir::East, &mut world).expect("a four-tube run");
        assert_eq!(run.points.len(), 5);
        assert_eq!(run.points[0], centre(entrance));
        assert_eq!(run.points[4], centre([3, 5, 0]));
        assert!(!run.ends_at_entrance);
        assert_eq!(run.exit, [3.5 + EXIT_PAST_TUBE, 5.5, 0.5]);
    }

    #[test]
    fn a_run_between_two_entrances_leaves_past_the_far_one() {
        let entrance = [-1, 5, 0];
        let mut cells = tubes(0, 2);
        cells.push(([2, 5, 0], Cell::Entrance(Dir::West)));
        let mut world = Row::new(cells);
        let run = plan(entrance, Dir::East, &mut world).expect("a run with a far entrance");
        assert_eq!(run.points.len(), 4);
        assert!(run.ends_at_entrance);
        assert_eq!(run.points[3], centre([2, 5, 0]));
        // 1.5 blocks past the far entrance's centre, along the travel direction.
        assert_eq!(run.exit, [2.5 + EXIT_PAST_ENTRANCE, 5.5, 0.5]);
    }

    #[test]
    fn a_too_short_run_does_not_travel() {
        let entrance = [-1, 5, 0];
        let mut world = Row::new(tubes(0, 1));
        assert_eq!(plan(entrance, Dir::East, &mut world), None);
        // Two entrances face to face with nothing between them: still too short.
        let mut world = Row::new(vec![([0, 5, 0], Cell::Entrance(Dir::West))]);
        assert_eq!(plan(entrance, Dir::East, &mut world), None);
        // A mouth facing the air.
        let mut world = Row::new(Vec::new());
        assert_eq!(plan(entrance, Dir::East, &mut world), None);
    }

    #[test]
    fn a_solid_wall_stops_the_run() {
        let entrance = [-1, 5, 0];
        let mut cells = tubes(0, 2);
        cells.push(([2, 5, 0], Cell::Other));
        cells.push(([3, 5, 0], Cell::Tube(Axis::EastWest)));
        let mut world = Row::new(cells);
        let run = plan(entrance, Dir::East, &mut world).expect("two tubes before the wall");
        assert_eq!(run.points.len(), 3);
        assert_eq!(run.points[2], centre([1, 5, 0]));
        assert_eq!(run.exit, [1.5 + EXIT_PAST_TUBE, 5.5, 0.5]);
    }

    #[test]
    fn a_tube_is_followed_only_along_its_axis() {
        let entrance = [-1, 5, 0];
        let mut cells = tubes(0, 2);
        // A corner tube one block south of the run: its state names north/south,
        // so the east/west run is not followed into it.
        cells.push(([2, 5, 1], Cell::Tube(Axis::NorthSouth)));
        cells.push(([2, 5, 0], Cell::Tube(Axis::EastWest)));
        let mut world = Row::new(cells);
        let run = plan(entrance, Dir::East, &mut world).expect("the straight part");
        assert_eq!(run.points.len(), 4);
        assert_eq!(run.points[3], centre([2, 5, 0]));
        assert_eq!(run.exit, [2.5 + EXIT_PAST_TUBE, 5.5, 0.5]);
    }

    #[test]
    fn a_run_follows_a_corner() {
        // An L like the in-game leg: entrance at x=-1 facing east, six tubes east,
        // a corner tube, six tubes south, a far entrance facing north.
        let entrance = [-1, 5, 0];
        let mut cells: Vec<([i32; 3], Cell)> = (0..6)
            .map(|x| ([x, 5, 0], Cell::Tube(Axis::EastWest)))
            .collect();
        cells.push(([6, 5, 0], Cell::Tube(Axis::NorthSouth)));
        cells.extend((1..7).map(|z| ([6, 5, z], Cell::Tube(Axis::NorthSouth))));
        cells.push(([6, 5, 7], Cell::Entrance(Dir::North)));
        let mut world = Row::new(cells);
        let run = plan(entrance, Dir::East, &mut world).expect("the L run");
        // entrance + 6 tubes east + corner + 6 tubes south + far entrance.
        assert_eq!(run.points.len(), 15);
        assert_eq!(run.points[7], centre([6, 5, 0]), "the corner");
        assert_eq!(run.points[14], centre([6, 5, 7]), "the far entrance");
        assert!(run.ends_at_entrance);
        // 1.5 past the far entrance's centre, along the last direction (south).
        assert_eq!(run.exit, [6.5, 5.5, 7.5 + EXIT_PAST_ENTRANCE]);
    }

    #[test]
    fn a_corner_takes_the_first_face_of_its_axis() {
        let entrance = [-1, 5, 0];
        let mut world = Row::new(vec![
            ([0, 5, 0], Cell::Tube(Axis::EastWest)),
            ([1, 5, 0], Cell::Tube(Axis::NorthSouth)),
            ([1, 5, -1], Cell::Tube(Axis::NorthSouth)),
            ([1, 5, 1], Cell::Tube(Axis::NorthSouth)),
        ]);
        let run = plan(entrance, Dir::East, &mut world).expect("the corner");
        // The jar lists north before south, so the run leaves north, not south.
        assert_eq!(run.points[3], centre([1, 5, -1]));
        assert_eq!(run.exit, [1.5, 5.5, -0.5 - EXIT_PAST_TUBE]);
    }

    #[test]
    fn a_tubes_axis_is_the_first_state_flag_the_jar_keeps() {
        assert_eq!(Axis::from_state(false, false, false), None);
        assert_eq!(Axis::from_state(true, false, false), Some(Axis::NorthSouth));
        // north/south outranks east/west, which outranks up/down (the jar's precedence).
        assert_eq!(Axis::from_state(true, true, true), Some(Axis::NorthSouth));
        assert_eq!(Axis::from_state(false, true, true), Some(Axis::EastWest));
        assert_eq!(Axis::from_state(false, false, true), Some(Axis::UpDown));
        // The two faces of an axis, in the order the jar lists them.
        assert_eq!(Axis::NorthSouth.faces(), [Dir::North, Dir::South]);
        assert_eq!(Axis::EastWest.faces(), [Dir::East, Dir::West]);
        assert_eq!(Axis::UpDown.faces(), [Dir::Up, Dir::Down]);
    }

    #[test]
    fn a_vertical_run_exits_downwards() {
        let entrance = [0, 20, 0];
        let mut cells: Vec<([i32; 3], Cell)> = (0..2)
            .map(|i| ([0, 19 - i, 0], Cell::Tube(Axis::UpDown)))
            .collect();
        cells.push(([0, 17, 0], Cell::Entrance(Dir::Up)));
        let mut world = Row::new(cells);
        let run = plan(entrance, Dir::Down, &mut world).expect("a downward run");
        assert_eq!(run.points.len(), 4);
        assert_eq!(run.exit, [0.5, 17.5 - EXIT_PAST_ENTRANCE, 0.5]);
    }

    #[test]
    fn a_ride_advances_the_jars_speed_a_tick() {
        let entrance = [-1, 5, 0];
        let mut cells = tubes(0, 2);
        cells.push(([2, 5, 0], Cell::Entrance(Dir::West)));
        let mut world = Row::new(cells);
        let run = plan(entrance, Dir::East, &mut world).expect("a run");
        // A traveller already in the mouth: the path is the three tubes plus the
        // 1.5-block exit, 4.5 blocks at 0.5 a tick.
        let mut ride = Ride::start(centre(entrance), &run, SPEED);
        assert!(!ride.finished());
        assert!(ride.advance());
        let after_one = ride.position();
        assert!((after_one[0] - 0.0).abs() < 1e-9, "{after_one:?}");
        assert!((after_one[1] - 5.5).abs() < 1e-9, "{after_one:?}");
        let mut ticks = 1;
        loop {
            ticks += 1;
            if !ride.advance() {
                break;
            }
            assert!(ticks < 1000, "the ride never finished");
        }
        assert_eq!(ticks, 9, "4.5 blocks at 0.5 a tick");
        assert_eq!(ride.position(), run.exit);
        assert!(ride.finished());
        // Finished rides stay finished.
        assert!(!ride.advance());
        assert_eq!(ride.position(), run.exit);
    }

    #[test]
    fn a_ride_never_overshoots_its_end() {
        let entrance = [-1, 5, 0];
        let mut world = Row::new(tubes(0, 3));
        let run = plan(entrance, Dir::East, &mut world).expect("a run");
        let mut ride = Ride::start(centre(entrance), &run, 100.0);
        assert!(!ride.advance());
        assert!(ride.finished());
        assert_eq!(ride.position(), run.exit);
    }

    #[test]
    fn a_traveller_behind_the_mouth_starts_from_where_they_stand() {
        let entrance = [-1, 5, 0];
        let mut world = Row::new(tubes(0, 3));
        let run = plan(entrance, Dir::East, &mut world).expect("a run");
        // The entry cell's centre: one block behind the mouth, feet on the floor.
        let start = centre(entry_cell(entrance, Dir::East));
        let start = [start[0], 5.0, start[2]];
        let mut ride = Ride::start(start, &run, SPEED);
        assert_eq!(ride.position(), start);
        assert!(ride.advance());
        let after_one = ride.position();
        // 0.5 of the 1.118-block pull to the mouth, along it: x rises, y rises.
        assert!(after_one[0] > start[0] && after_one[0] < centre(entrance)[0]);
        assert!(after_one[1] > start[1] && after_one[1] < centre(entrance)[1]);
    }

    #[test]
    fn a_ride_at_no_speed_does_not_hang() {
        let entrance = [-1, 5, 0];
        let mut world = Row::new(tubes(0, 3));
        let run = plan(entrance, Dir::East, &mut world).expect("a run");
        let mut ride = Ride::start(centre(entrance), &run, 0.0);
        assert!(ride.finished());
        assert!(!ride.advance());
    }

    #[test]
    fn the_mouth_is_the_cell_behind_the_entrance() {
        let entrance = [4, 6, 4];
        assert_eq!(entry_cell(entrance, Dir::East), [3, 6, 4]);
        assert_eq!(entry_cell(entrance, Dir::North), [4, 6, 5]);
        assert_eq!(entry_cell(entrance, Dir::Down), [4, 7, 4]);
        assert!(starts_ride([3, 6, 4], entrance, Dir::East));
        assert!(!starts_ride([5, 6, 4], entrance, Dir::East));
    }

    #[test]
    fn the_reentry_guard_lasts_two_seconds() {
        assert!(may_enter(0, None));
        assert!(!may_enter(10, Some(0)));
        assert!(!may_enter(39, Some(0)));
        assert!(may_enter(40, Some(0)));
    }

    #[test]
    fn the_tube_axis_names_match_the_block_state() {
        assert_eq!(Dir::North.axis(), "north_south");
        assert_eq!(Dir::South.axis(), "north_south");
        assert_eq!(Dir::East.axis(), "east_west");
        assert_eq!(Dir::West.axis(), "east_west");
        assert_eq!(Dir::Up.axis(), "up_down");
        assert_eq!(Dir::Down.axis(), "up_down");
    }

    #[test]
    fn the_default_blacklist_lets_every_kind_but_two_travel() {
        let config = EntityListConfig::default();
        for kind in [
            "minecraft:player",
            "minecraft:villager",
            "minecraft:wandering_trader",
            "minecraft:cow",
            "minecraft:armor_stand",
        ] {
            assert!(
                may_travel_with(&config, kind, false, false),
                "{kind} must travel"
            );
        }
        for kind in ["minecraft:wither", "minecraft:ender_dragon"] {
            assert!(
                !may_travel_with(&config, kind, false, false),
                "{kind} must stay"
            );
        }
        // A blacklist names exact registry ids: another namespace's `wither`, or a kind no
        // list mentions, still travels.
        assert!(may_travel_with(&config, "other:wither", false, false));
    }

    #[test]
    fn the_entity_sweep_runs_every_ten_ticks() {
        assert_eq!(ENTITY_SWEEP_TICKS, 10);
        assert!(!sweep_due(0), "the tick counter starts at 1");
        assert!(!sweep_due(ENTITY_SWEEP_TICKS - 1));
        assert!(sweep_due(ENTITY_SWEEP_TICKS));
        assert!(!sweep_due(ENTITY_SWEEP_TICKS + 1));
        assert!(sweep_due(3 * ENTITY_SWEEP_TICKS));
    }

    #[test]
    fn a_sneaking_traveller_is_not_pulled() {
        assert!(may_pull(0, None, false));
        assert!(!may_pull(0, None, true), "sneak refuses the pull");
        // The re-entry guard still applies while standing.
        assert!(!may_pull(REENTRY_TICKS - 1, Some(0), false));
        assert!(may_pull(REENTRY_TICKS, Some(0), false));
        assert!(!may_pull(REENTRY_TICKS, Some(0), true));
    }

    #[test]
    fn an_entity_stands_in_the_cell_its_feet_are_in() {
        assert_eq!(feet_cell([199.5, 101.0, 0.5]), [199, 101, 0]);
        // Negative coordinates floor downwards, as `BlockPos.containing` does.
        assert_eq!(feet_cell([-0.5, 64.2, -0.5]), [-1, 64, -1]);
        assert_eq!(feet_cell([3.0, 5.99, 7.0]), [3, 5, 7]);
    }

    /// The jar's entity-list defaults with one mode.
    fn with_mode(mode: EntityListMode) -> EntityListConfig {
        EntityListConfig {
            mode,
            ..EntityListConfig::default()
        }
    }

    #[test]
    fn the_entity_list_modes_are_the_jars() {
        use EntityListMode::*;
        for mode in [TagOnly, Whitelist, Blacklist, TagWithBlacklist] {
            assert_eq!(EntityListMode::from_name(mode.name()), Some(mode));
        }
        // The config writes the constant's name; a player may type it in any case.
        assert_eq!(EntityListMode::from_name(" whitelist "), Some(Whitelist));
        assert_eq!(
            EntityListMode::from_name("TAG_WITH_BLACKLIST"),
            Some(TagWithBlacklist)
        );
        assert_eq!(EntityListMode::from_name("EVERYTHING"), None);
    }

    #[test]
    fn the_whitelist_mode_takes_only_listed_kinds() {
        let mut config = with_mode(EntityListMode::Whitelist);
        config.whitelist = vec!["minecraft:villager".to_owned()];
        let travels = |kind: &str, in_tag: bool| may_travel_with(&config, kind, in_tag, false);
        // The tag does not matter in this mode.
        assert!(travels("minecraft:villager", false));
        assert!(travels("minecraft:villager", true));
        assert!(!travels("minecraft:cow", true), "not whitelisted");
    }

    #[test]
    fn the_blacklist_mode_refuses_only_listed_kinds() {
        let config = EntityListConfig::default();
        let travels = |kind: &str| may_travel_with(&config, kind, false, false);
        assert!(!travels("minecraft:wither"));
        assert!(travels("minecraft:cow"));
        // The blacklist names exact registry ids, not a suffix.
        assert!(travels("other:wither"));
    }

    #[test]
    fn the_tag_modes_read_the_traveller_tag() {
        let tag_only = with_mode(EntityListMode::TagOnly);
        assert!(may_travel_with(&tag_only, "minecraft:cow", true, false));
        assert!(
            !may_travel_with(&tag_only, "minecraft:zombie", false, false),
            "TAG_ONLY rides tag members only, whatever the blacklist says"
        );
        let tag_and_blacklist = with_mode(EntityListMode::TagWithBlacklist);
        assert!(may_travel_with(
            &tag_and_blacklist,
            "minecraft:cow",
            true,
            false
        ));
        assert!(
            !may_travel_with(&tag_and_blacklist, "minecraft:wither", true, false),
            "the blacklist still refuses a tag member"
        );
        assert!(
            !may_travel_with(&tag_and_blacklist, "minecraft:zombie", false, false),
            "the tag still refuses a non-member"
        );
    }

    #[test]
    fn a_spectator_never_travels_in_any_mode() {
        for mode in [
            EntityListMode::TagOnly,
            EntityListMode::Whitelist,
            EntityListMode::Blacklist,
            EntityListMode::TagWithBlacklist,
        ] {
            let config = with_mode(mode);
            assert!(
                !may_travel_with(&config, "minecraft:player", true, true),
                "{mode:?}"
            );
        }
    }

    #[test]
    fn a_config_parses_its_jars_keys() {
        let text = r#"
            # a comment
            [Travel Settings]
            entityListMode = "WHITELIST"
            entityWhitelist = ["minecraft:villager", "minecraft:cow"]
            entityBlacklist = ["minecraft:pig"]
            speedMultiplier = 2.0
        "#;
        let config = parse_entity_list(text);
        assert_eq!(config.mode, EntityListMode::Whitelist);
        assert_eq!(
            config.whitelist,
            vec!["minecraft:villager".to_owned(), "minecraft:cow".to_owned()]
        );
        assert_eq!(config.blacklist, vec!["minecraft:pig".to_owned()]);
        let default = EntityListConfig::default();
        // Missing keys keep the jar's defaults.
        assert_eq!(parse_entity_list(""), default);
        // A mode or list that cannot be read keeps the default too.
        let bad_mode = parse_entity_list("entityListMode = \"SIDEWAYS\"");
        assert_eq!(bad_mode.mode, EntityListMode::Blacklist);
        let bad_list = parse_entity_list("entityWhitelist = [oops");
        assert_eq!(bad_list.whitelist, default.whitelist);
    }

    #[test]
    fn the_default_config_is_written_and_read_back() {
        let default = EntityListConfig::default();
        let text = format_entity_list(&default);
        let mode_line = "entityListMode = \"BLACKLIST\"";
        assert!(text.contains(mode_line), "{text}");
        assert_eq!(
            parse_entity_list(&text),
            default,
            "the written file reads back as the default"
        );
        let other = EntityListConfig {
            mode: EntityListMode::TagOnly,
            whitelist: vec!["minecraft:salmon".to_owned()],
            ..EntityListConfig::default()
        };
        assert_eq!(parse_entity_list(&format_entity_list(&other)), other);
    }

    #[test]
    fn a_suction_particle_starts_outside_the_mouth_and_flies_in() {
        let centre = [10.5, 5.5, 0.5];
        // An entrance facing east: the mouth opens west, so the particle starts
        // west of the centre, and the middle draws leave it on the axis.
        let (start, motion) = suction_particle(centre, Dir::East, 0.5, 0.5, 0.0);
        assert_eq!(start, [9.5, 5.5, 0.5]);
        assert!((motion[0] - 0.05).abs() < 1e-12, "{motion:?}");
        assert!(
            motion[1].abs() < 1e-12 && motion[2].abs() < 1e-12,
            "{motion:?}"
        );
        // The two draws spread it across the mouth's face: half a block up and
        // half a block along the face's second tangent, and the depth draw adds
        // a whole block to the distance.
        let (start, _) = suction_particle(centre, Dir::East, 1.0, 0.0, 0.5);
        assert!((start[0] - 9.0).abs() < 1e-12, "{start:?}");
        assert!((start[1] - 6.0).abs() < 1e-12, "{start:?}");
        assert!((start[2] - 1.0).abs() < 1e-12, "{start:?}");
        // A mouth pointing down opens up: the particle starts above the centre
        // and falls toward it. For a vertical face the jar's first tangent is X.
        let (start, motion) = suction_particle(centre, Dir::Down, 0.5, 0.5, 0.0);
        assert_eq!(start, [10.5, 6.5, 0.5]);
        assert!((motion[1] + 0.05).abs() < 1e-12, "{motion:?}");
    }

    #[test]
    fn a_suction_particle_accelerates_and_fades_by_its_age() {
        let velocity = [0.05, 0.0, 0.0];
        // A new particle has not moved and is invisible.
        let (delta, alpha) = suction_step(0, 15, velocity);
        assert_eq!(delta, [0.0; 3]);
        assert_eq!(alpha, 0.0);
        // Halfway through: 5 * 0.5^2 = 1.25 times the velocity, at its most opaque
        // (0.5 of the way up the fade, over the 1.5 scale).
        let (delta, alpha) = suction_step(15, 30, [0.04, 0.0, 0.0]);
        assert!((delta[0] - 0.05).abs() < 1e-12, "{delta:?}");
        assert!((alpha - 1.0 / 3.0).abs() < 1e-6, "{alpha}");
        // At the end: five times the velocity, fully transparent again.
        let (delta, alpha) = suction_step(15, 15, velocity);
        assert!((delta[0] - 0.25).abs() < 1e-12, "{delta:?}");
        assert_eq!(alpha, 0.0);
        // Past the end the game removes it; the fade clamps at zero, never negative.
        let (_, alpha) = suction_step(20, 15, velocity);
        assert_eq!(alpha, 0.0);
    }
}
