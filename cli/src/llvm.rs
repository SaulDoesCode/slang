use super::{die, read, stem, Opts};
use std::{env, fs, io, process::Command};

fn compile_object(ir: &str, object: &str) {
    let clang = env::var_os("S3_CLANG");
    let mut cmd = Command::new(clang.as_deref().unwrap_or("clang".as_ref()));
    match cmd
        .args([
            "-O3",
            "-march=native",
            "-fPIC",
            "-c",
            "-x",
            "ir",
            ir,
            "-o",
            object,
        ])
        .status()
    {
        Ok(s) if s.success() => return,
        Ok(_) => die("clang could not compile the LLVM module"),
        Err(e) if clang.is_none() && e.kind() == io::ErrorKind::NotFound => (),
        Err(e) => die(&format!("clang: {e}")),
    }
    let py = env::var_os("S3_PYTHON").unwrap_or_else(|| "python3".into());
    let ok = Command::new(py)
        .args(["-c", include_str!("llvm.py"), ir, object])
        .status();
    if !matches!(ok, Ok(s) if s.success()) {
        die("LLVM object generation failed. Install clang or Python with llvmlite.")
    }
}

fn native_helper(dir: &str, mode: &str) {
    let image = match mode {
        "compiler" => {
            let source = s3_core::bend::standalone::compiler_source();
            let image = s3_core::bend::standalone::build_loops(&source, None)
                .unwrap_or_else(|e| die(&e));
            fs::write(format!("{dir}/slangc.s"), source).unwrap_or_else(|e| die(&e.to_string()));
            super::publish_image(&format!("{dir}/slangc"), &image);
            return;
        }
        "emitter" => s3_core::bend::standalone::build_loops(
            &s3_core::bend::standalone::emitter_source(), None,
        ),
        "operands" => s3_core::bend::standalone::build_loops(
            s3_core::bend::standalone::OPERANDS.source, None,
        ),
        "scan" => s3_core::bend::standalone::build_loops(
            s3_core::bend::llvm::STAGES[0].source, None,
        ),
        "refine-loops" => s3_core::bend::standalone::build_loops(
            include_str!("../../examples/standalone-refine.s"), None,
        ),
        "refine" => s3_core::bend::standalone::build_refine(),
        "plan" => s3_core::bend::standalone::build_plan(),
        "unit" | "weighted" => s3_core::bend::standalone::build_cells(mode == "weighted"),
        _ => unreachable!(),
    }.unwrap_or_else(|e| die(&e));
    let mode = match mode {
        "emitter" => s3_core::bend::standalone::EMITTER.name,
        "refine-loops" => "refine",
        _ => mode,
    };
    let out = if matches!(mode, "scan" | "operands" | "loops") { format!("{dir}/{mode}") } else { format!("{dir}/walk-{mode}") };
    super::publish_image(&out, &image);
    eprintln!("s3 stages: built {out}");
}

/// Bootstrap directly from the s sources embedded in this compiler. Executables
/// are independent of the checkout and never auto-rebuild against another s3.
pub fn bootstrap(args: &[String]) {
    use std::io::Write;
    use std::process::Stdio;
    if let [mode, flag, dir] = args {
        if matches!(mode.as_str(), "--operands" | "--emitter" | "--compiler" | "--scan" | "--unit" | "--weighted" | "--plan" | "--refine" | "--refine-loops") && flag == "-o" {
            fs::create_dir_all(dir).unwrap_or_else(|e| die(&e.to_string()));
            if matches!(mode.as_str(), "--emitter" | "--operands") {
                native_helper(dir, "operands");
                native_helper(dir, "emitter");
            } else {
                native_helper(dir, &mode[2..]);
            }
            return;
        }
    }
    let minimal = args.first().is_some_and(|flag| flag == "--standalone");
    let [flag, dir] = &args[usize::from(minimal)..] else {
        die("expected s3 stages [--standalone] -o directory")
    };
    if flag != "-o" {
        die("expected s3 stages [--standalone] -o directory");
    }
    fs::create_dir_all(dir).unwrap_or_else(|e| die(&format!("{dir}: {e}")));
    // Only install native helpers on hosts that can execute the emitted ELF.
    let native_walk = minimal && cfg!(all(target_os = "linux", target_arch = "x86_64"));
    if native_walk {
        native_helper(dir, "operands");
        native_helper(dir, "emitter");
        native_helper(dir, "refine");
        native_helper(dir, "plan");
        native_helper(dir, "unit");
        native_helper(dir, "weighted");
    }
    let rustc = env::var_os("S3_RUSTC").unwrap_or_else(|| "rustc".into());
    for stage in s3_core::bend::llvm::STAGES.into_iter().chain([s3_core::bend::llvm::WALK, s3_core::bend::llvm::ELF]) {
        if native_walk && stage.name == "scan" {
            native_helper(dir, "scan");
            continue;
        }
        if native_walk && stage.name == "walk" {
            continue;
        }
        if minimal && !matches!(stage.name, "scan" | "walk" | "elf") {
            continue;
        }
        let title = format!("<s3-{}.s>", stage.name);
        let host = s3_core::bend::build_rs(stage.source, &title, None)
            .unwrap_or_else(|e| die(&format!("{title}: {e}")));
        let out =
            std::path::Path::new(dir).join(format!("{}{}", stage.name, env::consts::EXE_SUFFIX));
        let mut child = Command::new(&rustc)
            .args([
                "--edition=2021",
                if minimal { "-Copt-level=0" } else { "-O" },
                "-Ccodegen-units=1",
                "-Cpanic=abort",
                "--crate-name",
                stage.name,
                "-o",
            ])
            .arg(&out)
            .arg("-")
            .stdin(Stdio::piped())
            .spawn()
            .unwrap_or_else(|e| die(&format!("rustc: {e}")));
        let sent = child.stdin.take().unwrap().write_all(host.as_bytes());
        drop(host);
        let status = child
            .wait()
            .unwrap_or_else(|e| die(&format!("{title}: {e}")));
        if !status.success() || sent.is_err() {
            die(&format!("could not compile {title}"));
        }
        eprintln!("s3 stages: built {}", out.display());
    }
}

pub fn build(o: Opts) {
    if o.native.is_some() || !o.embeds.is_empty() || !o.fold || o.file.ends_with(".json") {
        die("expected s3 llvm program.s [-o binary|module.ll] [--keep]")
    }
    let out = o.out.clone().unwrap_or_else(|| stem(&o.file));
    let emit_only = out.ends_with(".ll");
    let ll = if emit_only {
        out.clone()
    } else {
        format!("{out}.ll")
    };
    // Do not overwrite or remove an existing .rs or .o beside the requested binary.
    let staging = format!("{out}.s3-{}", std::process::id());
    let base = if o.keep {
        out.clone()
    } else {
        format!("{staging}/host")
    };
    let rs = format!("{base}.rs");
    let obj = format!("{base}.o");
    let source = fs::canonicalize(&o.file).unwrap_or_else(|e| die(&format!("{}: {e}", o.file)));
    for path in [&out, &ll, &rs, &obj] {
        if fs::canonicalize(path).ok().as_ref() == Some(&source) {
            die("output would overwrite the input program");
        }
    }
    let src = read(&o.file);
    let (host, kernels) = match o.stages.as_deref() {
        Some(dir) => {
            let path = fs::canonicalize(dir).unwrap_or_else(|e| die(&format!("{dir}: {e}")));
            for stage in s3_core::bend::llvm::STAGES {
                let file = path.join(format!("{}{}", stage.name, env::consts::EXE_SUFFIX));
                if !file.is_file() {
                    die(&format!("missing compiled stage {}", file.display()));
                }
            }
            eprintln!("s3 llvm: using compiled stages from {}", path.display());
            s3_core::bend::build_llvm_with_stages(&src, &o.file, path)
        }
        None => s3_core::bend::build_llvm(&src, &o.file),
    }
    .unwrap_or_else(|e| {
        o.decision(&src, "unavailable", &Default::default(), Some(&e), true);
        unreachable!()
    });
    eprintln!(
        "s3 llvm: {} LLVM kernels, {} Rust maps",
        kernels.count,
        kernels.skipped.len()
    );
    for reason in &kernels.skipped {
        eprintln!("  Rust map {reason}");
    }
    o.llvm_decision(&src, &kernels, emit_only);
    if !emit_only && !o.keep {
        fs::create_dir(&staging).unwrap_or_else(|e| die(&format!("{staging}: {e}")));
    }
    let mut rustc = Command::new(env::var_os("S3_RUSTC").unwrap_or_else(|| "rustc".into()));
    if kernels.count > 0 {
        fs::write(&ll, kernels.ir).unwrap_or_else(|e| die(&format!("{ll}: {e}")));
        if emit_only {
            return;
        }
        compile_object(&ll, &obj);
        let path = fs::canonicalize(&obj).unwrap_or_else(|e| die(&format!("{obj}: {e}")));
        rustc.arg("-C").arg(format!("link-arg={}", path.display()));
    }
    fs::write(&rs, host).unwrap_or_else(|e| die(&format!("{rs}: {e}")));
    let status = rustc
        .args([
            "--edition",
            "2021",
            "--crate-name",
            "s_llvm",
            "-O",
            "-Cpanic=abort",
            "-o",
            &out,
            &rs,
        ])
        .status()
        .unwrap_or_else(|e| die(&format!("rustc: {e}")));
    if !status.success() {
        die("could not link the LLVM program");
    }
    if !o.keep {
        let _ = fs::remove_file(rs);
        if kernels.count > 0 {
            let _ = fs::remove_file(obj);
        }
        let _ = fs::remove_dir(staging);
    }
}
