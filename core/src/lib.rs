pub mod bend;
pub mod build;
pub mod compile;
mod inflate;
mod archive;
mod paths;
mod data;
mod flat;
pub mod docs;
pub mod graph;
pub mod json;
pub mod lanes;
pub mod machine;
pub mod ops;
pub mod part;
pub mod pix;
pub mod query;
pub mod stored;
pub mod rt;
pub mod session;
mod sys;
pub mod strike;
pub mod textform;
pub mod wire;
pub mod world;
pub mod zone;

/// The standard library, available to every program by path (`std/core.s.`).
/// A file on disk at the same path takes precedence.
pub static LIB: &[(&str, &str)] = &[
    ("std/core.s", include_str!("../std/core.s")),
    ("std/line.s", include_str!("../std/line.s")),
    ("std/text.s", include_str!("../std/text.s")),
    ("std/modules.s", include_str!("../std/modules.s")),
    ("std/csv.s", include_str!("../std/csv.s")),
    ("std/stats.s", include_str!("../std/stats.s")),
    ("std/gem.s", include_str!("../std/gem.s")),
    ("std/money.s", include_str!("../std/money.s")),
    ("std/sh.s", include_str!("../std/sh.s")),
    ("std/sys.s", include_str!("../std/sys.s")),
    ("std/bytes.s", include_str!("../std/bytes.s")),
    ("std/entries.s", include_str!("../std/entries.s")),
    ("std/tar.s", include_str!("../std/tar.s")),
    ("std/inflate.s", include_str!("../std/inflate.s")),
    ("std/streams.s", include_str!("../std/streams.s")),
    ("std/gzip.s", include_str!("../std/gzip.s")),
    ("std/zip.s", include_str!("../std/zip.s")),
    ("std/epub.s", include_str!("../std/epub.s")),
    ("std/path.s", include_str!("../std/path.s")),
    ("std/archive.s", include_str!("../std/archive.s")),
    ("std/integers.s", include_str!("../std/integers.s")),
    ("std/flats.s", include_str!("../std/flats.s")),
    ("std/flatgem.s", include_str!("../std/flatgem.s")),
    ("std/flatread.s", include_str!("../std/flatread.s")),
    ("std/flatpack.s", include_str!("../std/flatpack.s")),
    ("std/flatsearch.s", include_str!("../std/flatsearch.s")),
    ("std/flatstage.s", include_str!("../std/flatstage.s")),
    ("std/flatwrite.s", include_str!("../std/flatwrite.s")),
    ("std/flatsdb.s", include_str!("../std/flatsdb.s")),
    ("std/time.s", include_str!("../std/time.s")),
    ("std/math.s", include_str!("../std/math.s")),
    ("std/vec.s", include_str!("../std/vec.s")),
    ("std/vec3.s", include_str!("../std/vec3.s")),
    ("std/quat.s", include_str!("../std/quat.s")),
    ("std/curve.s", include_str!("../std/curve.s")),
    ("std/noise.s", include_str!("../std/noise.s")),
    ("std/sequence.s", include_str!("../std/sequence.s")),
    ("std/color.s", include_str!("../std/color.s")),
    ("std/dither.s", include_str!("../std/dither.s")),
    ("std/field.s", include_str!("../std/field.s")),
    ("std/music.s", include_str!("../std/music.s")),
    ("std/media.s", include_str!("../std/media.s")),
    ("std/mixture.s", include_str!("../std/mixture.s")),
    ("std/check.s", include_str!("../std/check.s")),
    ("std/all.s", include_str!("../std/all.s")),
    ("std/logic.s", include_str!("../std/logic.s")),
    ("std/datum.s", include_str!("../std/datum.s")),
];
