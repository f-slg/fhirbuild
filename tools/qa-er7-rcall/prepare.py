"""Create a temporary QA crate reusing exact checked-out converter byte prefix."""
import hashlib, pathlib, shutil, sys, tomllib
source=pathlib.Path(sys.argv[1]).resolve()
work=pathlib.Path(sys.argv[2]).resolve()
qa=work/"abi"
(qa/"src").mkdir(parents=True)
original=(source/"rust/er7/src/main.rs").read_bytes()
marker=b"\nfn read_u32("
assert original.count(marker)==1
prefix=original.split(marker,1)[0]
assert b"fn convert_for(" in prefix and b"fn convert_oru(" in prefix
# Only exclude the independent CLI framing/I/O driver which follows this marker.
for name in ("adt.rs","oru.rs"):
    p=source/"rust/er7/src"/name
    shutil.copyfile(p,qa/"src"/name)
    print("SOURCE",name,hashlib.sha256(p.read_bytes()).hexdigest())
(qa/"src/lib.rs").write_bytes(prefix+b"\n"+(source/"tools/qa-er7-rcall/ffi.rs").read_bytes())
print("EXACT_CONVERTER_PREFIX_SHA256",hashlib.sha256(prefix).hexdigest())
crate=source/"rust/er7"
assert '"' not in crate.as_posix()
(qa/"Cargo.toml").write_text(
    '[package]\nname="fhirbuild-er7-qa-ffi"\nversion="0.0.1"\nedition="2021"\npublish=false\n'
    '[lib]\ncrate-type=["staticlib"]\n[dependencies]\n'
    f'fhirbuild-er7={{path="{crate.as_posix()}"}}\nsha2="=0.10.9"\n',encoding="utf-8")
# Keep all original locked packages/checksums exactly and add only the local QA root.
original_lock=(crate/"Cargo.lock").read_text(encoding="utf-8")
root='\n[[package]]\nname = "fhirbuild-er7-qa-ffi"\nversion = "0.0.1"\ndependencies = [\n "fhirbuild-er7",\n "sha2",\n]\n'
next_pkg='\n[[package]]\nname = "generic-array"'
assert original_lock.count(next_pkg)==1
new_lock=original_lock.replace(next_pkg,root+next_pkg)
(qa/"Cargo.lock").write_text(new_lock,encoding="utf-8")
old=tomllib.loads(original_lock)["package"]
new=tomllib.loads(new_lock)["package"]
assert [p for p in new if p["name"]!="fhirbuild-er7-qa-ffi"]==old
print("EXACT_LOCKED_DEPENDENCIES",len(old),"one local QA root added")
shutil.copyfile(source/"tools/qa-er7-rcall/bridge.c",work/"bridge.c")
