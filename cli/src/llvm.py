"""Host object writer when clang is unavailable."""
from pathlib import Path
import sys

from llvmlite import binding as llvm

llvm.initialize_native_target()
llvm.initialize_native_asmprinter()
module = llvm.parse_assembly(Path(sys.argv[1]).read_text(encoding="utf8"))
module.verify()
machine = llvm.Target.from_default_triple().create_target_machine(
    cpu=llvm.get_host_cpu_name(), opt=3, reloc="pic"
)
module.triple = llvm.get_default_triple()
module.data_layout = str(machine.target_data)
passes = llvm.create_pass_builder(machine, llvm.create_pipeline_tuning_options(speed_level=3))
passes.getModulePassManager().run(module, passes)
module.verify()
Path(sys.argv[2]).write_bytes(machine.emit_object(module))
