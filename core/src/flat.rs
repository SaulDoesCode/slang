// A small text snapshot store for the db_* interface. No legacy format is assumed.
use crate::json::J;
use std::collections::BTreeMap;
use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};

const HEADER: &str = "s3-snapshot-v1\n";
type Rows = BTreeMap<String, String>;
type Reply = Result<String, String>;

pub struct Store {
    path: PathBuf,
    rows: Rows,
    pending: Option<Rows>,
}

fn load(path: &Path) -> Result<Option<Rows>, String> {
    let text = match fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(e) => return Err(e.to_string()),
    };
    let body = text.strip_prefix(HEADER).ok_or("unknown store format")?;
    let J::Obj(values) = J::strict(body).map_err(|_| "invalid snapshot")? else {
        return Err("invalid snapshot".into());
    };
    let mut rows = Rows::new();
    for (k, v) in values {
        let J::Str(s) = v else {
            return Err("invalid snapshot".into());
        };
        if rows.insert(k, s).is_some() {
            return Err("duplicate key".into());
        }
    }
    Ok(Some(rows))
}

// A single create_new sidecar excludes other s3 writers during compare and publish.
// A crash can leave the sidecar behind. Never steal it from a live writer.
fn publish(path: &Path, base: Option<&Rows>, next: &Rows) -> Result<(), String> {
    let mut name = path.as_os_str().to_owned();
    name.push(".pending");
    let tmp = PathBuf::from(name);
    let mut f = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&tmp)
        .map_err(|e| {
            if e.kind() == std::io::ErrorKind::AlreadyExists {
                "store busy".into()
            } else {
                e.to_string()
            }
        })?;
    let result = (|| {
        if load(path)?.as_ref() != base {
            return Err("store changed".into());
        }
        let mut out = String::from(HEADER);
        out.push('{');
        for (i, (k, v)) in next.iter().enumerate() {
            if i != 0 {
                out.push(',')
            }
            crate::json::quote(k, &mut out);
            out.push(':');
            crate::json::quote(v, &mut out);
        }
        out.push_str("}\n");
        f.write_all(out.as_bytes())
            .and_then(|_| f.sync_all())
            .map_err(|e| e.to_string())?;
        drop(f);
        fs::rename(&tmp, path).map_err(|e| e.to_string())
    })();
    if result.is_err() {
        let _ = fs::remove_file(tmp);
    }
    result
}

impl Store {
    // Defer even file creation until successful completion of the query.
    pub(crate) fn query(name: &str) -> Result<(Self, bool), String> {
        let path = PathBuf::from(name);
        if path.extension().and_then(|e| e.to_str()) != Some("s3db") {
            return Err("expected .s3db path".into());
        }
        let base = load(&path)?;
        let exists = base.is_some();
        let rows = base.unwrap_or_default();
        Ok((Self { path, pending: Some(rows.clone()), rows }, exists))
    }

    pub(crate) fn staged(&mut self) -> &mut Rows {
        self.pending.as_mut().expect("active query")
    }

    pub(crate) fn finish(self, existed: bool) -> Result<(), String> {
        let next = self.pending.expect("active query");
        if next == self.rows { return Ok(()) }
        publish(&self.path, existed.then_some(&self.rows), &next)
    }

    pub fn open(name: &str) -> Result<Self, String> {
        let path = PathBuf::from(name);
        if path.extension().and_then(|e| e.to_str()) != Some("s3db") {
            return Err("expected .s3db path".into());
        }
        let rows = match load(&path)? {
            Some(rows) => rows,
            None => {
                let empty = Rows::new();
                publish(&path, None, &empty)?;
                empty
            }
        };
        Ok(Self {
            path,
            rows,
            pending: None,
        })
    }

    pub fn call(&mut self, word: &str, args: &[&str]) -> Reply {
        let view = self.pending.as_ref().unwrap_or(&self.rows);
        match word {
            "db_get" => return view.get(args[0]).cloned().ok_or_else(|| "missing".into()),
            "db_keys" => return Ok(J::Arr(view.keys().cloned().map(J::Str).collect()).dump()),
            "db_begin" => {
                if self.pending.is_some() {
                    return Err("transaction active".into());
                }
                self.pending = Some(self.rows.clone());
            }
            "db_rollback" => {
                self.pending.take().ok_or("no transaction")?;
            }
            "db_commit" => {
                let next = self.pending.as_ref().ok_or("no transaction")?;
                publish(&self.path, Some(&self.rows), next)?;
                self.rows = self.pending.take().unwrap();
            }
            "db_put" | "db_del" => {
                let change = |rows: &mut Rows| -> Result<(), String> {
                    if word == "db_put" {
                        rows.insert(args[0].into(), args[1].into());
                    } else {
                        rows.remove(args[0]).ok_or("missing")?;
                    }
                    Ok(())
                };
                if let Some(rows) = self.pending.as_mut() {
                    change(rows)?;
                } else {
                    let mut next = self.rows.clone();
                    change(&mut next)?;
                    publish(&self.path, Some(&self.rows), &next)?;
                    self.rows = next;
                }
            }
            _ => return Err("unknown command".into()),
        }
        Ok(String::new())
    }
}
