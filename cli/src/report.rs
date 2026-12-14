//! A build-time backend decision. The process exit status still determines
//! whether writing the artifact and linking it succeeded.
use super::{die, Opts};
use s3_core::{bend::llvm::Kernels, json::J};

fn text(s: &str) -> J {
    J::Str(s.to_owned())
}

// Map emission can run backward and several variants can share one fork.
// Index the main source once, in the same units as the lane scanner.
fn position(lines: &[usize], offset: Option<u32>) -> J {
    let Some(at) = offset else { return J::Null };
    let line = lines.partition_point(|&start| start <= at as usize);
    let column = at as usize - lines[line - 1] + 1;
    J::obj()
        .with("offset", J::Num(at as f64))
        .with("line", J::Num(line as f64))
        .with("column", J::Num(column as f64))
}

impl Opts {
    pub fn decision(
        &self,
        source: &str,
        mode: &str,
        kernels: &Kernels,
        reason: Option<&str>,
        reject: bool,
    ) {
        if self.report {
            let mut dependencies = vec![text("rust_host")];
            if mode == "machine" {
                dependencies.push(text("embedded_machine"));
            }
            if kernels.count > 0 {
                dependencies.push(text("linked_llvm_kernels"));
            }
            if kernels.uses_data {
                dependencies.push(text("embedded_data"));
            }
            if kernels.auto_rebuild {
                dependencies.push(text("s3_and_rustc_on_source_change"));
            }
            if mode == "unavailable" {
                dependencies.clear();
            }
            let mut lines = vec![0];
            if kernels.sites.iter().any(|site| site.at.is_some()) {
                lines.extend(
                    source
                        .chars()
                        .enumerate()
                        .filter_map(|(i, c)| (c == '\n').then_some(i + 1)),
                );
            }
            let maps = kernels
                .sites
                .iter()
                .map(|site| {
                    J::obj()
                        .with("function", text(&format!("f{}", site.function)))
                        .with("position", position(&lines, site.at))
                        .with("backend", text(site.backend))
                        .with("fallback", site.fallback.as_deref().map_or(J::Null, text))
                })
                .collect();
            let count =
                |kind| J::Num(kernels.sites.iter().filter(|s| s.backend == kind).count() as f64);
            let report = J::obj()
                .with("schema", text("s3.backend.v1"))
                .with("source", text(&self.file))
                .with("requested", text(self.backend))
                .with("mode", text(mode))
                .with("strict", J::Bool(self.strict))
                .with("accepted", J::Bool(!reject))
                .with("reason", reason.map_or(J::Null, text))
                .with("llvm_kernels", J::Num(kernels.count as f64))
                .with("rust_kernels", count("rust_kernel"))
                .with("rust_maps", count("rust_map"))
                .with("fusions", J::Num(kernels.fusions as f64))
                .with("dependencies", J::Arr(dependencies))
                .with("maps", J::Arr(maps));
            println!("{}", report.dump());
        }
        if reject {
            die(reason.unwrap_or("backend rejected"));
        }
    }

    pub fn llvm_decision(&self, source: &str, kernels: &Kernels, ir_only: bool) {
        let (mode, reason) = if kernels.count == 0 {
            ("native", Some("no eligible numeric maps to emit"))
        } else if !kernels.skipped.is_empty() {
            ("mixed", Some("some maps require Rust"))
        } else {
            ("llvm", None)
        };
        let reject = (self.strict && mode != "llvm") || (ir_only && kernels.count == 0);
        self.decision(source, mode, kernels, reason, reject);
    }
}
