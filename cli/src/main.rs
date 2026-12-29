mod llvm;
mod report;
mod wav;
use s3_core::build::build;
use s3_core::compile::{compile_spec, compile_with};
use s3_core::json::J;
use s3_core::ops::import_text;
use s3_core::rt::{s_main, Entry, Program};
use s3_core::session::Spec;
use s3_core::world::World;
use std::path::Path;
use std::process::{exit, Command};

static INTERP: Program = Program::with_lib(s3_core::LIB);

const USAGE: &str = "usage:
  s3 file.s [args...]                     run an s program
  s3 run file.s|world.json [args...] [--ticks n] [--lockstep] [--one-thread] [--net-here]
                                          run a program or a world headless; thread and
                                          rpc zones get threads, net zones connect to hosts
  s3 serve addr world.json                host the net zones of a world for programs
                                          that run it elsewhere
  s3 rs file.s|world.json [-o out.rs] [-e file]... [-n native.rs] [--no-fold]
                                          emit one Rust program. Fold the deterministic
                                          prefix and independent literal arithmetic
                                          after input unless --no-fold is set
  s3 build file.s|world.json [-o bin] [-e file]... [-n native.rs] [--keep] [--no-fold]
                                          emit and compile with rustc -O
  s3 query [--dry] store.s3db space file.s [args...]
  s3 standalone [--stages dir] [--i32-input | --loops] file.s -o bin  scalars, integer maps and folds in ELF for Linux x86-64
  s3 native file.s [-o bin|out.rs] [--strict] [--report]
                                          compile the specialized program with Rust
  s3 stages -o directory                  build the six s compiler stages
  s3 stages --compiler -o directory       install slangc and its source (loop profile, stdin to ELF)
  s3 stages --emitter -o directory        install freestanding loop reader and emitter (also --operands)
  s3 stages --scan -o directory           install the freestanding source scanner
  s3 stages --refine-loops -o directory   install the ordinary Slang walk-refine stage
  s3 stages --refine -o directory         build freestanding weighted state refinement
  s3 stages --plan -o directory           build the freestanding sparse fallback planner
  s3 stages --weighted -o directory       build the freestanding walk-weighted stage
  s3 stages --unit -o directory           build the freestanding walk-unit stage
  s3 stages --standalone -o directory     build scan, elf and standalone walk stages
  s3 llvm [--stages directory] file.s [-o bin|kernels.ll] [--keep] [--strict] [--report]
                                          compile numeric forks with LLVM or emit their IR
    --report                              print the backend decision as JSON on stdout
    --strict                              require machine-free native or LLVM for every map
  s3 import file.s [-o world.json]        an s program as a world
  s3 text world.json [-o w.world.s]       the whole world as s text (plates, spheres, devices,
                                          wires, zones, assemblies); runs and builds as a world
  s3 json w.world.s [-o world.json]       a world text as world JSON
  s3 export world.json [-o dir]           a world as s text, one file per zone
  s3 lane-js file.s -o lane.mjs           export a numeric map as a scalar JS function
  s3 wgsl file.s -o kernel.wgsl           extract a single numeric lane as a WebGPU shader
  s3 wgsl --fragment file.s -o pixels.wgsl [--cpu pixels.mjs]
                                          export RGB24 pixels and an optional JavaScript fallback
  s3 wav score.txt -o new.wav              mix 48 kHz mono PCM clips into a new file
  s3 version";

fn die(m: &str) -> ! {
    eprintln!("s3: {}", m);
    exit(2)
}

fn read(p: &str) -> String {
    match std::fs::read(p) {
        Ok(b) => String::from_utf8_lossy(&b).into_owned(),
        Err(e) => die(&format!("{}: {}", p, e)),
    }
}

struct Opts {
    file: String,
    out: Option<String>,
    embeds: Vec<(String, String)>,
    native: Option<String>,
    keep: bool,
    fold: bool,
    backend: &'static str,
    strict: bool,
    report: bool,
    stages: Option<String>,
    forward: Vec<String>,
}

fn opts(a: &[String]) -> Opts {
    parse_opts(a, "")
}

fn parse_opts(a: &[String], backend: &'static str) -> Opts {
    let mut o = Opts { file: String::new(), out: None, embeds: Vec::new(), native: None, keep: false, fold: true,
        backend, strict: false, report: false, stages: None, forward: Vec::new() };
    let mut i = 0;
    while i < a.len() {
        let start = i;
        match a[i].as_str() {
            "--report" | "--strict" if !backend.is_empty() => {
                if a[i] == "--report" { o.report = true; } else { o.strict = true; }
                i += 1;
                continue;
            }
            "--stages" if backend == "llvm" => {
                i += 1;
                o.stages = Some(a.get(i).cloned().unwrap_or_else(|| die("--stages needs a directory")));
            }
            "-o" => {
                i += 1;
                o.out = Some(a.get(i).cloned().unwrap_or_else(|| die("-o needs a path")));
            }
            "-e" => {
                i += 1;
                let p = a.get(i).cloned().unwrap_or_else(|| die("-e needs a path"));
                let t = read(&p);
                o.embeds.push((p, t));
            }
            "-n" | "--native" => {
                i += 1;
                let p = a.get(i).cloned().unwrap_or_else(|| die("-n needs a path"));
                o.native = Some(read(&p));
            }
            "--keep" => o.keep = true,
            "--no-fold" => o.fold = false,
            f if o.file.is_empty() => o.file = f.to_string(),
            f => die(&format!("unexpected argument '{}'\n{}", f, USAGE)),
        }
        // Preserve option values verbatim when delegating to build or rs.
        if backend == "native" { o.forward.extend_from_slice(&a[start..=i]); }
        i += 1;
    }
    if o.file.is_empty() {
        die(USAGE)
    }
    o
}

fn load_world(p: &str) -> World {
    if p.ends_with(".world.s") {
        return s3_core::textform::world_from_text(&read(p)).unwrap_or_else(|e| die(&format!("{}: {}", p, e)));
    }
    let j = J::parse(&read(p)).unwrap_or_else(|e| die(&format!("{}: {}", p, e)));
    World::from_json(&j).unwrap_or_else(|e| die(&format!("{}: {}", p, e)))
}

fn spec_of(w: &World) -> Spec {
    match build(w) {
        Ok(s) => s,
        Err(ps) => die(&ps.iter().map(|p| p.msg.clone()).collect::<Vec<_>>().join("\n")),
    }
}

fn is_world(p: &str) -> bool {
    p.ends_with(".json") || p.ends_with(".world.s")
}

fn emit(o: &Opts) -> String {
    if is_world(&o.file) {
        let w = load_world(&o.file);
        let spec = spec_of(&w);
        let units: Vec<String> = spec.units.iter().map(|u| u.text.clone()).collect();
        let main = spec.units[spec.zones[0].unit].text.clone();
        return compile_spec(&spec.to_json().dump(), &units, &main, s3_core::LIB, o.native.as_deref()).unwrap_or_else(|e| die(&e));
    }
    let src = read(&o.file);
    let (rs, note) = compile_with((&o.file, &src), &o.embeds, s3_core::LIB, o.native.as_deref(), o.fold).unwrap_or_else(|e| die(&e));
    if !note.is_empty() {
        eprintln!("s3: {}", note);
    }
    rs
}

fn stem(p: &str) -> String {
    Path::new(p).file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_else(|| "out".into())
}

fn run_world(path: &str, rest: &[String]) -> ! {
    let w = load_world(path);
    let spec = spec_of(&w);
    if let Some(d) = Path::new(path).parent() {
        let _ = s3_core::rt::BASE.set(d.to_path_buf());
    }
    s3_core::rt::CLI.store(true, std::sync::atomic::Ordering::Relaxed);
    let args = rest.to_vec();
    let h = std::thread::Builder::new()
        .stack_size(s3_core::rt::MAIN_STACK)
        .spawn(move || s3_core::part::world_main(spec, &INTERP, args, "s3"))
        .expect("spawn");
    exit(h.join().unwrap_or(101))
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.first().map(|s| s.as_str()) {
        None => s_main(&INTERP, Entry::File("./main.s".into()), Vec::new()),
        Some("-h") | Some("--help") | Some("help") => {
            println!("{}", USAGE);
        }
        Some("lane-js") => {
            if a.len() != 4 || a[2] != "-o" || a[1] == a[3] { die(USAGE); }
            let code = s3_core::bend::build_lane_js(&read(&a[1]), &a[1]).unwrap_or_else(|e| die(&e));
            std::fs::write(&a[3], code).unwrap_or_else(|e| die(&format!("{}: {e}", a[3])));
        }
        Some("wgsl") => {
            let fragment = a.get(1).map(String::as_str) == Some("--fragment");
            let args = &a[1 + usize::from(fragment)..];
            if !(args.len() == 3 || (fragment && args.len() == 5 && args[3] == "--cpu"))
                || args[1] != "-o" || args[0] == args[2]
                || (args.len() == 5 && (args[4] == args[0] || args[4] == args[2])) {
                die(USAGE);
            }
            let src = read(&args[0]);
            let write = |path: &str, code: String| {
                std::fs::write(path, code).unwrap_or_else(|e| die(&format!("{path}: {e}")));
            };
            if fragment {
                let (gpu, cpu) = s3_core::bend::build_fragment(&src, &args[0]).unwrap_or_else(|e| die(&e));
                write(&args[2], gpu);
                if let Some(path) = args.get(4) { write(path, cpu); }
            } else {
                write(&args[2], s3_core::bend::build_wgsl(&src, &args[0]).unwrap_or_else(|e| die(&e)));
            }
        }
        Some("wav") => {
            if a.len() != 4 || a[2] != "-o" { die(USAGE); }
            wav::run(&a[1], &a[3]).unwrap_or_else(|e| die(&e));
        }
        Some("version") | Some("-V") | Some("--version") => {
            println!("s3 {}", env!("CARGO_PKG_VERSION"));
        }
        Some("run") | Some("--src") => {
            let f = a.get(1).cloned().unwrap_or_else(|| die(USAGE));
            if is_world(&f) {
                run_world(&f, &a[2..])
            }
            s_main(&INTERP, Entry::File(f), a[2..].to_vec())
        }
        Some("text") => {
            let o = opts(&a[1..]);
            let w = load_world(&o.file);
            let t = s3_core::textform::world_text(&w);
            match &o.out {
                Some(p) => std::fs::write(p, t).unwrap_or_else(|e| die(&format!("{}: {}", p, e))),
                None => print!("{}", t),
            }
        }
        Some("json") => {
            let o = opts(&a[1..]);
            let w = load_world(&o.file);
            let t = w.to_json().pretty();
            match &o.out {
                Some(p) => std::fs::write(p, t).unwrap_or_else(|e| die(&format!("{}: {}", p, e))),
                None => println!("{}", t),
            }
        }
        Some("serve") => {
            let (addr, f) = match (a.get(1), a.get(2)) {
                (Some(x), Some(f)) => (x.clone(), f.clone()),
                _ => die(USAGE),
            };
            let mut rest = vec!["--serve".to_string(), addr];
            rest.extend(a[3..].iter().cloned());
            run_world(&f, &rest)
        }
        Some("rs") => {
            let o = opts(&a[1..]);
            let rs = emit(&o);
            match &o.out {
                Some(p) => std::fs::write(p, rs).unwrap_or_else(|e| die(&format!("{}: {}", p, e))),
                None => print!("{}", rs),
            }
        }
        Some("build") => {
            let o = opts(&a[1..]);
            let rs = emit(&o);
            let bin = o.out.clone().unwrap_or_else(|| stem(&o.file));
            let rsp = format!("{}.rs", bin);
            std::fs::write(&rsp, rs).unwrap_or_else(|e| die(&format!("{}: {}", rsp, e)));
            let st = Command::new("rustc")
                .args(["-O", "--edition", "2021", "--crate-name", "s_program", "-o", &bin, &rsp])
                .status()
                .unwrap_or_else(|e| die(&format!("rustc: {}", e)));
            if !o.keep {
                let _ = std::fs::remove_file(&rsp);
            }
            if !st.success() {
                die("rustc failed")
            }
        }
        Some("bend") => {
            let o = opts(&a[1..]);
            if o.native.is_some() {
                die("s3 bend: words written in Rust (-n) are not built here yet; s3 build takes them")
            }
            if o.file.ends_with(".json") {
                die("s3 bend: worlds are not built here yet; s3 build takes them")
            }
            let src = read(&o.file);
            let (text, effs) = s3_core::bend::build(&src, &o.file).unwrap_or_else(|e| die(&format!("s3 bend: {}", e)));
            let out = o.out.clone().unwrap_or_else(|| stem(&o.file));
            let bend = if out.ends_with(".bend") { out.clone() } else { format!("{}.bend", out.trim_end_matches(".c").trim_end_matches(".js").trim_end_matches(".mjs")) };
            std::fs::write(&bend, &text).unwrap_or_else(|e| die(&format!("{}: {}", bend, e)));
            let dir = Path::new(&bend).parent().map(|d| d.to_path_buf()).unwrap_or_default();
            for (n, t) in effs {
                let p = dir.join(n);
                std::fs::write(&p, t).unwrap_or_else(|e| die(&format!("{}: {}", p.display(), e)));
            }
            if out != bend {
                let cmd = std::env::var("S3_BEND").unwrap_or_else(|_| "bend".to_string());
                let mut c = if cmd.ends_with(".ts") {
                    let mut c = Command::new("bun");
                    c.arg(&cmd);
                    c
                } else {
                    Command::new(&cmd)
                };
                let st = c.arg(&bend).arg("-o").arg(&out).status().unwrap_or_else(|e| die(&format!("{}: {}", cmd, e)));
                if !st.success() {
                    die(&format!("bend failed on {}", bend))
                }
            }
        }
        Some("stages") => llvm::bootstrap(&a[1..]),
        Some("llvm") => llvm::build(parse_opts(&a[1..], "llvm")),
        Some("query") => {
            let dry = a.get(1).map(String::as_str) == Some("--dry");
            let [store, space, file, args @ ..] = &a[1 + usize::from(dry)..] else { die(USAGE) };
            let (store, space, src, args) = (store.clone(), space.clone(), read(file), args.to_vec());
            if let Some(dir) = Path::new(file).parent() {
                let _ = s3_core::rt::BASE.set(dir.to_path_buf());
            }
            std::thread::Builder::new().stack_size(s3_core::rt::MAIN_STACK)
                .spawn(move || s3_core::stored::run(&store, &space, &src, args, dry))
                .unwrap_or_else(|e| die(&e.to_string())).join()
                .unwrap_or_else(|_| die("query failed")).unwrap_or_else(|e| die(&e));
        }
        Some("standalone") => {
            let (stages, args) = match &a[1..] {
                [opt, dir, rest @ ..] if opt == "--stages" => (Some(std::path::PathBuf::from(dir)), rest),
                rest => (None, rest),
            };
            use s3_core::bend::standalone::{build, build_columns, build_loops};
            type Compiler = fn(&str, Option<&Path>) -> Result<Vec<u8>, String>;
            let (compile, args): (Compiler, _) = match args {
                [opt, rest @ ..] if opt == "--loops" => (build_loops, rest),
                [opt, rest @ ..] if opt == "--i32-input" => (build_columns, rest),
                rest => (build, rest),
            };
            let [file, flag, out] = args else { die(USAGE) };
            if flag != "-o" { die(USAGE) }
            let src = read(file);
            let image = std::thread::Builder::new().stack_size(s3_core::rt::MAIN_STACK)
                .spawn(move || compile(&src, stages.as_deref()))
                .unwrap_or_else(|e| die(&e.to_string())).join()
                .unwrap_or_else(|_| die("standalone compiler failed")).unwrap_or_else(|e| die(&e));
            if Path::new(file).canonicalize().ok() == Path::new(out).canonicalize().ok() {
                die("output must differ from input")
            }
            publish_image(out, &image);
        }
        Some("native") => {
            let o = parse_opts(&a[1..], "native");
            // what the machine-free build cannot write is built with the machine in it, as
            // s3 build builds it: every program builds, and says which way it was built
            let with_machine = |why: &str| -> ! {
                o.decision("", "machine", &Default::default(), Some(why), o.strict);
                eprintln!("s3 native: {}; built with the machine in it, as s3 build does", why);
                let me = std::env::current_exe().unwrap_or_else(|e| die(&e.to_string()));
                let out = o.out.clone().unwrap_or_default();
                let how = if out.ends_with(".rs") { "rs" } else { "build" };
                let st = Command::new(me).arg(how).args(&o.forward).status().unwrap_or_else(|e| die(&e.to_string()));
                exit(st.code().unwrap_or(1))
            };
            if o.native.is_some() {
                with_machine("words written in Rust (-n) run on the machine")
            }
            if o.file.ends_with(".json") {
                with_machine("a world runs on the machine")
            }
            let src = read(&o.file);
            let out = o.out.clone().unwrap_or_else(|| stem(&o.file));
            // a program built to a binary builds itself again from the s files it was built
            // from when one of them changes, with this s3
            let again = if out.ends_with(".rs") { None } else { std::env::current_exe().ok().map(|p| p.to_string_lossy().into_owned()) };
            let (text, kernels) = match s3_core::bend::build_native(&src, &o.file, again, o.strict) {
                Ok(t) => t,
                Err(e) => with_machine(&e),
            };
            o.decision(&src, "native", &kernels, None, false);
            let rs = if out.ends_with(".rs") { out.clone() } else { format!("{}.rs", out) };
            std::fs::write(&rs, &text).unwrap_or_else(|e| die(&format!("{}: {}", rs, e)));
            if out != rs {
                let rustc = std::env::var("S3_RUSTC").unwrap_or_else(|_| "rustc".to_string());
                // the pieces compiled before are kept beside the program: a piece whose text did
                // not change is not compiled again
                let inc = format!("{}.pieces", out);
                let st = Command::new(&rustc)
                    .args(["--edition", "2021", "--crate-name", "s_native", "-O", "-C", "panic=abort", "-C"])
                    .arg(format!("incremental={}", inc))
                    .arg("-o")
                    .arg(&out)
                    .arg(&rs)
                    .status()
                    .unwrap_or_else(|e| die(&format!("{}: {}", rustc, e)));
                if !st.success() {
                    die(&format!("rustc failed on {}", rs))
                }
            }
        }
        Some("import") => {
            let o = opts(&a[1..]);
            let w = import_text(&stem(&o.file), &read(&o.file)).unwrap_or_else(|e| die(&e));
            let out = o.out.clone().unwrap_or_else(|| format!("{}.json", stem(&o.file)));
            std::fs::write(&out, w.to_json().pretty()).unwrap_or_else(|e| die(&format!("{}: {}", out, e)));
        }
        Some("export") => {
            let o = opts(&a[1..]);
            let w = load_world(&o.file);
            let spec = spec_of(&w);
            let dir = o.out.clone().unwrap_or_else(|| ".".into());
            let _ = std::fs::create_dir_all(&dir);
            let base = stem(&o.file);
            for z in &spec.zones {
                let name = if z.name == "main" { format!("{}.s", base) } else { format!("{}.{}.s", base, z.name) };
                let p = Path::new(&dir).join(name);
                std::fs::write(&p, &spec.units[z.unit].text).unwrap_or_else(|e| die(&format!("{}: {}", p.display(), e)));
            }
            let g = J::Arr(spec.zones.iter().map(|z| z.graph.clone().with("zone", z.name.clone().into())).collect());
            let p = Path::new(&dir).join(format!("{}.graph.json", base));
            std::fs::write(&p, g.pretty()).unwrap_or_else(|e| die(&format!("{}: {}", p.display(), e)));
        }
        Some(_) => {
            if is_world(&a[0]) {
                run_world(&a[0].clone(), &a[1..])
            }
            s_main(&INTERP, Entry::File(a[0].clone()), a[1..].to_vec())
        }
    }
}

fn publish_image(out: &str, image: &[u8]) {
    let tmp = format!("{out}.{}.tmp", std::process::id());
    let mut f = std::fs::File::create_new(&tmp).unwrap_or_else(|e| die(&e.to_string()));
    let publish = || -> std::io::Result<()> {
        use std::io::Write;
        f.write_all(image)?;
        #[cfg(unix)] {
            use std::os::unix::fs::PermissionsExt;
            f.set_permissions(std::fs::Permissions::from_mode(0o755))?;
        }
        drop(f);
        std::fs::rename(&tmp, out)
    };
    if let Err(e) = publish() {
        let _ = std::fs::remove_file(tmp);
        die(&e.to_string())
    }
}
