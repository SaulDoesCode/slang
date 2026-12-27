"""Exercise both source scanners and the existing frame lifetime."""
import os
from pathlib import Path
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
example = (root / "examples/private.s").read_text()

module = (root / "examples/private-module.s").read_text()
caller = "{ {outer} > } border$ {outer layout} layout@ "
use = " table.heading. table.rule. border. {~layout~} >"
expected_table = ["----------", "Name   Qty", "----------", "----------", "outer", "outer layout"]

with TemporaryDirectory() as folder:
    source = Path(folder) / "private.s"
    binary = Path(folder) / "private"
    code = Path(folder) / "private.rs"
    image = [s3, "standalone", source, "-o", binary]
    interpreter = [s3, "run", source]
    (Path(folder) / "table.s").write_text(module)
    source.write_text(caller + "table.s." + use)
    assert check_output(interpreter, cwd=folder) == "".join("\n " + x for x in expected_table).encode()
    for program, expected in [
        (caller + "{ " + module + " } install$ install." + use, expected_table),
        ("{ ⟨inner⟩private { {private} > } inner$ 0 0 == inner.? } last$ last.", ["private"]),
        (example, ["inner", "count 5", "middle", "9", "77", "outer"]),
        ("⟨tally⟩private 12 tally# tally~ > {tally} >", ["12", "tally"]),
        ("{ ⟨value⟩private value; value~ > } test$ test. test.", ["1", "1"]),
        ("{ ⟨café⟩private {yes} café@ {~café~} > } test$ test.", ["yes"]),
    ]:
        source.write_text(program)
        output = "".join("\n " + x for x in expected).encode()
        assert check_output(interpreter) == output, program
        check_call(image)
        assert check_output([binary]) == output, program
        check_call([s3, "native", "--strict", source, "-o", code])
        check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", binary])
        assert check_output([binary]) == output, program

    for bad in ["⟨⟩private", "⟨argc⟩private", "⟨a a⟩private", "⟨:x⟩private",
                "⟨x⟩private ⟨y⟩private", "1 x# ⟨x⟩private"]:
        source.write_text(bad + " 4 x# x~ >")
        for command in [interpreter, image]:
            result = run(command, capture_output=True)
            assert result.returncode and b"private" in result.stderr, (command, bad, result.stderr)
    print("Private declarations, nested calls, interpolation and rejection checks passed")
