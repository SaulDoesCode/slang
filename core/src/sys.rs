// Shared by the interpreter, compiled runtime and native host.
pub fn sys_number(word: &str) -> f64 {
    use std::time::{Instant, SystemTime, UNIX_EPOCH};
    static START: std::sync::OnceLock<Instant> = std::sync::OnceLock::new();
    match word {
        "sys_pid" => std::process::id() as f64,
        "sys_mono_ms" => START.get_or_init(Instant::now).elapsed().as_millis() as f64,
        "sys_unix" | "sys_unix_ms" => {
            let ns = match SystemTime::now().duration_since(UNIX_EPOCH) {
                Ok(d) => d.as_nanos() as i128,
                Err(e) => -(e.duration().as_nanos() as i128),
            };
            ns.div_euclid(if word == "sys_unix" {
                1_000_000_000
            } else {
                1_000_000
            }) as f64
        }
        _ => unreachable!("unknown system operation"),
    }
}
