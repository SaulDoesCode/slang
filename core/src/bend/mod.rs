// s → Bend 2: the residue of the machine's build-time run, written as Bend.
mod choices;
mod constants;
mod outline;
pub mod emit;
pub mod emit_rs;
mod emit_wgsl;
pub mod ir;
pub mod standalone;
pub mod llvm;
pub mod opt;
pub mod pe;
pub mod pieces;
pub mod pixfold;
pub mod forkfuse;
pub mod drains;

/// The Bend program for an s program, and the effect files it imports, as (name, text).
pub fn build(src: &str, title: &str) -> Result<(String, Vec<(&'static str, &'static str)>), String> {
    let src = src.to_string();
    let title = title.to_string();
    let h = std::thread::Builder::new()
        .stack_size(1 << 30)
        .spawn(move || -> Result<String, String> {
            let lib: Vec<(String, String)> = crate::LIB.iter().map(|(p, s)| (p.to_string(), s.to_string())).collect();
            let mut pe = pe::Pe::new(lib, &src);
            if std::path::Path::new(&title).is_file() {
                pe.pull(&title, src.as_bytes());
            }
            let main = pe.run_main(&src)?;
            let mut main = main;
            let mut owned: Vec<Option<ir::Fun>> = std::mem::take(&mut pe.funs).into_iter().map(|f| f.fun.map(std::rc::Rc::unwrap_or_clone)).collect();
            let mut tys = std::mem::take(&mut pe.tys);
            if std::env::var("S3_NO_FOLD").is_err() {
                opt::run(&mut owned, &mut main, &mut tys);
                pixfold::run(&mut main, &mut owned);
            }
            // Bend runs IO on one thread: each worker's block is written where it was sent
            for f in owned.iter_mut().flatten() {
                f.body.stmts = ir::inline_spawns(&f.body.stmts);
            }
            main.stmts = ir::inline_spawns(&main.stmts);
            // the files it was built from, checked before anything runs
            if !pe.pulled.is_empty() {
                let list: Vec<String> = pe.pulled.iter().map(|(p, h)| format!("{}\t{:016x}", p, h)).collect();
                let raw = tys.len() as u32;
                tys.push(ir::Ty::S);
                main.stmts.insert(0, ir::Stmt::Fx("pulled", ir::Ex::Str(std::rc::Rc::from(list.join("\n").as_str())), ir::Ex::Str(std::rc::Rc::from("")), raw));
            }
            let funs: Vec<Option<&ir::Fun>> = owned.iter().map(|f| f.as_ref()).collect();
            let mut e = emit::Emit::new(&funs, &tys, &pe.keysets);
            e.lmaps = pe.lmaps.into_iter().map(|m| m.1).collect();
            Ok(e.program(&main, &title))
        })
        .map_err(|e| e.to_string())?;
    let text = h.join().map_err(|_| "s3 bend: the build-time run failed".to_string())??;
    Ok((text, vec![("s_read_line.c", emit::READ_LINE_C), ("s_read_line.js", emit::READ_LINE_JS), ("s_fx.c", emit::FX_C), ("s_fx.js", emit::FX_JS)]))
}

/// The Rust program for an s program: the same residue, with no machine in it.
/// `again`: the s3 to build it again with when a file it was built from changes; the program
/// stops and says so when there is none.
pub fn build_rs(src: &str, title: &str, again: Option<String>) -> Result<String, String> {
    build_native(src, title, again, false).map(|(host, _)| host)
}

/// Native host and the same final-pass map decisions used for LLVM reporting.
pub fn build_native(src: &str, title: &str, again: Option<String>, strict: bool) -> Result<(String, llvm::Kernels), String> {
    build_host(src, title, again, None, strict)
}

/// A Rust host and an LLVM module for eligible numeric forks.
pub fn build_llvm(src: &str, title: &str) -> Result<(String, llvm::Kernels), String> {
    build_host(src, title, None, Some(llvm::Kernels::default()), false)
}

/// Extract one live numeric lane, without exporting its host program.
pub fn build_wgsl(src: &str, title: &str) -> Result<String, String> {
    shader(src, title, None).map(|k| k.ir)
}

/// A full-screen RGB24 shader and a matching CPU pixel function.
pub fn build_fragment(src: &str, title: &str) -> Result<(String, String), String> {
    let k = shader(src, title, Some(String::new()))?;
    Ok((k.ir, k.pixel_js.expect("requested CPU pixels")))
}

/// Export a scalar numeric map with its live captures as positional arguments.
pub fn build_lane_js(src: &str, title: &str) -> Result<String, String> {
    let options = llvm::Kernels { lane_js: true, ..Default::default() };
    let (_, kernels) = build_host(src, title, None, Some(options), false)?;
    if !kernels.skipped.is_empty() {
        return Err(format!("unsupported JS maps: {}", kernels.skipped.join(", ")));
    }
    if kernels.count != 1 {
        return Err(format!("lane-js requires one live numeric map, found {}", kernels.count));
    }
    Ok(kernels.ir)
}

fn shader(src: &str, title: &str, pixel_js: Option<String>) -> Result<llvm::Kernels, String> {
    let options = llvm::Kernels { wgsl: true, pixel_js, ..Default::default() };
    let (_, kernels) = build_host(src, title, None, Some(options), false)?;
    if !kernels.skipped.is_empty() {
        return Err(format!("unsupported WGSL maps: {}", kernels.skipped.join(", ")));
    }
    if kernels.count != 1 {
        return Err(format!("WGSL requires one live numeric map, found {}", kernels.count));
    }
    Ok(kernels)
}

/// Use a caller-selected directory of native s stages for this build only.
pub fn build_llvm_with_stages(src: &str, title: &str, dir: std::path::PathBuf) -> Result<(String, llvm::Kernels), String> {
    build_host(src, title, None, Some(llvm::Kernels { stages: Some(dir), ..Default::default() }), false)
}

fn build_host(src: &str, title: &str, again: Option<String>, llvm: Option<llvm::Kernels>, strict: bool) -> Result<(String, llvm::Kernels), String> {
    let src = src.to_string();
    let title = title.to_string();
    let h = std::thread::Builder::new()
        .stack_size(1 << 30)
        .spawn(move || -> Result<(String, llvm::Kernels), String> {
            let lib: Vec<(String, String)> = crate::LIB.iter().map(|(p, s)| (p.to_string(), s.to_string())).collect();
            let mut pe = pe::Pe::new(lib, &src);
            pe.native = true;
            pe.scanner = llvm.as_ref().and_then(|k| k.stages.clone());
            if std::path::Path::new(&title).is_file() {
                pe.pull(&title, src.as_bytes());
            }
            let result = pe.run_main(&src);
            // Even a speculative path may not swallow a broken scanner.
            if let Some(error) = pe.scan_error.take() {
                return Err(error);
            }
            let mut main = result?;
            let mut owned: Vec<Option<ir::Fun>> = std::mem::take(&mut pe.funs).into_iter().map(|f| f.fun.map(std::rc::Rc::unwrap_or_clone)).collect();
            let mut tys = std::mem::take(&mut pe.tys);
            let mut made = Vec::new();
            if std::env::var("S3_NO_FOLD").is_err() {
                constants::run(&mut owned, &mut main);
                opt::run(&mut owned, &mut main, &mut tys);
                choices::run(&mut main, &mut owned, &mut tys, &mut pe.fork_at);
                if std::env::var("S3_NO_DRAINS").is_err() {
                    drains::run(&mut owned, &mut tys);
                }
                if std::env::var("S3_NO_FORKFUSE").is_err() {
                    made = forkfuse::run(&mut main, &mut owned, &mut tys);
                }
                pixfold::run(&mut main, &mut owned);
            }
            // Outline large scalar programs by specialized IR size. Edits to
            // the assembler must not silently disable the bootstrap pass.
            if llvm.is_none() && tys.len() >= 4096 && pe.fork_at.is_empty() && pe.lmaps.is_empty() {
                outline::run(&mut owned, &mut tys, &mut main);
            }
            let funs: Vec<Option<&ir::Fun>> = owned.iter().map(|f| f.as_ref()).collect();
            let mut e = emit_rs::EmitRs::new(&funs, &tys, &pe.keysets);
            e.lmaps = pe.lmaps.into_iter().map(|m| m.1).collect();
            e.fork_at = pe.fork_at;
            let fusions = made.len();
            e.strict_rebuild = strict;
            for (c, a, b) in made {
                if let Some(at) = e.fork_at.get(&b).copied() {
                    e.fork_at.insert(c, at);
                }
                e.inl.extend([a, b]);
            }
            e.pulled = pe.pulled;
            e.again = match (again, std::fs::canonicalize(&title)) {
                (Some(s3), Ok(main)) => Some((s3, main.to_string_lossy().into_owned())),
                _ => None,
            };
            let (host, mut kernels) = e.program_with_llvm(&main, &title, llvm);
            kernels.fusions = fusions;
            if let Some(err) = kernels.error.take() {
                let target = if kernels.wgsl { "WGSL" } else { "LLVM" };
                return Err(format!("{target} writer failed: {err}"));
            }
            Ok((host, kernels))
        })
        .map_err(|e| e.to_string())?;
    h.join().map_err(|_| "s3 native: the build-time run failed".to_string())?
}
