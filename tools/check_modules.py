"""Run scoped file imports through the release CLI with only the embedded library."""
import os
from pathlib import Path
from subprocess import check_output
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
heading = ["----------", "Name   Qty", "----------"]

with TemporaryDirectory() as folder:
    here = Path(folder)
    (here / "table.s").write_text((root / "examples/table.s").read_text())
    (here / "bad.s").write_text("{rule rule} exports <-! {unexpected} >")

    def check(program, lines):
        source = here / "scope.s"
        source.write_text(program)
        actual = check_output([s3, "run", source], cwd=here).decode()
        assert actual == "".join("\n " + line for line in lines), (program, actual)

    check((root / "examples/scoped.s").read_text(),
          [*heading, "outer rule", "----------", *heading, "outer rule", "outer border"])
    check("std/modules.s. {table.s} {rule} {{table.s} {heading} {heading.} using rule.} using",
          [*heading, "----------"])
    check("std/modules.s. sentinel {table.s} {heading} {heading..} using >", [*heading, "sentinel"])
    check("std/modules.s. {border} table.s.. >!", ["unknown export"])
    for path, names, error in [
        ("bad.s", "rule", "duplicate module name"),
        ("table.s", "rule rule", "duplicate module name"),
        ("table.s", "rule border", "unknown export"),
        ("table.s", "head", "unknown export"),
        ("table.s", "", "empty module list"),
        ("table.s", "rule$", "invalid module name"),
        ("table.s.. > ", "rule", "invalid module name"),
    ]:
        check(f"std/modules.s. sentinel {{{path}}} {{{names}}} {{ {{unexpected}} > }} using >!",
              ["sentinel " + error])
    print("Scoped imports, nested calls, isolation and module diagnostics passed")
