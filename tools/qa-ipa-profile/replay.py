"""Official published profile replay and installed R intake, same exact bytes.
All validation and R fixture/intake runtime uses loopback-only network namespace.
"""
import json,os,pathlib,re,shutil,subprocess,sys,tempfile
qa=pathlib.Path(__file__).resolve().parent
core=pathlib.Path(os.environ["QA_VALIDATOR_SOURCE"])
sys.path.insert(0,str(core/"tools"))
from validator_r4_replay import JAR_SHA,sha,jar_fetch,unpack_verified
from validator_cache_discovery import download,inspect,ROOTS,MAX_TOTAL
from validator_r4_surveillance_graph import manifest,verify_working,isolated_run
names=("BaseMissingIdentifier","ProfilePositive","ProfileMissingIdentifier")
def r_offline(script,*args):
    host=os.readlink("/proc/self/ns/net")
    command=["sudo","unshare","--net","--fork","--","bash","-c",r'''
set -euo pipefail
host="$1"; shift
[[ "$(readlink /proc/self/ns/net)" != "$host" ]]
[[ "$(ip -o link show | awk -F'[: ]+' '{print $2}')" == lo ]]
[[ -z "$(ip -o route show)" && -z "$(ip -6 -o route show)" ]]
echo 'Verified isolated R namespace: loopback only, no routes'
user="$1"; shift
path="$1"; shift
rlibs="$1"; shift
exec runuser -u "$user" -- env PATH="$path" R_LIBS_USER="$rlibs" TZ=UTC "$@"
''',"_",host,os.environ["USER"],os.environ["PATH"],os.environ.get("R_LIBS_USER",""),
       shutil.which("Rscript"),"--vanilla",str(script),*(str(x) for x in args)]
    subprocess.run(command,check=True,timeout=60)
def main():
    base=json.loads((core/"docs/validator-r4-observed-cache.json").read_bytes())
    extra=json.loads((qa/"ipa-lock.json").read_bytes())
    assert base["discovery_run"]==51985678656 and base["count"]==5
    assert extra["discovery_run"]==52030717462 and extra["total_count"]==8
    entries={(p["name"],p["version"]):p for p in base["packages"]+extra["packages"]}
    assert len(entries)==8 and set(ROOTS)<=set(entries)
    assert all(tuple(d) in entries for p in entries.values() for d in p["dependencies"])
    assert ("hl7.fhir.uv.ipa","1.0.0") in entries
    packages={name+"#"+version for name,version in entries}
    with tempfile.TemporaryDirectory(prefix="ipa-profile-qa-") as tmp:
        work=pathlib.Path(tmp)
        master=work/"verified-master";master.mkdir()
        home=work/"home";home.mkdir()
        cache=home/".fhir/packages";cache.parent.mkdir()
        classes=work/"classes";classes.mkdir();txcache=work/"txcache";txcache.mkdir()
        java_tmp=work/"java-tmp";java_tmp.mkdir()
        fixtures=work/"fixtures";fixtures.mkdir();outputs=work/"outcomes";outputs.mkdir()
        configs=work/"configs";configs.mkdir()
        total=0
        for (name,version),p in entries.items():
            archive=work/"package.tgz"
            download(f"https://packages2.fhir.org/packages/{name}/{version}",archive,MAX_TOTAL-total)
            total+=archive.stat().st_size
            assert archive.stat().st_size==p["bytes"] and sha(archive)==p["sha256"],"archive pin mismatch"
            deps,count,expanded=inspect(archive,name,version)
            assert [list(x) for x in deps]==p["dependencies"] and count==p["members"] and expanded==p["expanded_bytes"]
            unpack_verified(archive,master/f"{name}#{version}");archive.unlink()
            print(f"Verified package {name}#{version} SHA256 {p['sha256']}",flush=True)
        assert total==extra["total_bytes"]
        profile=master/"hl7.fhir.uv.ipa#1.0.0/package/StructureDefinition-ipa-patient.json"
        assert sha(profile)==extra["profile"]["sha256"]
        sd=json.loads(profile.read_bytes())
        assert sd["url"]==extra["profile"]["url"] and sd["version"]=="1.0.0"
        assert [e["min"] for e in sd["snapshot"]["element"] if e["path"]=="Patient.identifier"]==[1]
        original=manifest(master);original_dirs={str(p.relative_to(master)) for p in master.rglob("*") if p.is_dir()}
        shutil.copytree(master,cache);assert manifest(cache)==original
        jar=work/"validator_cli.jar";jar_fetch(jar)
        r_offline(qa/"fixtures.R",fixtures)
        # Verify exact controlled change before invoking independent validator.
        basep=json.loads((fixtures/"BaseMissingIdentifier.json").read_bytes())["entry"][0]["resource"]
        yes=json.loads((fixtures/"ProfilePositive.json").read_bytes())["entry"][0]["resource"]
        no=json.loads((fixtures/"ProfileMissingIdentifier.json").read_bytes())["entry"][0]["resource"]
        assert {k:v for k,v in yes.items() if k!="identifier"}==no
        assert {k:v for k,v in no.items() if k!="meta"}==basep
        assert no["meta"]["profile"]==[extra["profile"]["url"]+"|1.0.0"] and "identifier" not in basep
        for n in names:print(f"FIXTURE {n} SHA256 {sha(fixtures/(n+'.json'))}",flush=True)
        wrapper=work/"isolated.sh"
        wrapper.write_text(r"""#!/bin/bash
set -euo pipefail
host_ns="$1"; shift
[[ "$(readlink /proc/self/ns/net)" != "$host_ns" ]] || exit 80
[[ "$(ip -o link show | awk -F'[: ]+' '{print $2}')" == lo ]] || exit 81
[[ -z "$(ip -o route show)" ]] || exit 82
[[ -z "$(ip -6 -o route show)" ]] || exit 83
ulimit -f 65536
echo 'Verified isolated namespace: loopback only, no routes'
user="$1"; shift
home="$1"; shift
exec runuser -u "$user" -- env -i PATH=/usr/bin:/bin HOME="$home" LANG=C.UTF-8 "$@"
""")
        javac=shutil.which("javac");java=shutil.which("java")
        assert javac and java
        source=qa/"OfflineIpaProfileValidator.java"
        code,log=isolated_run(work,wrapper,home,[javac,"-J-Djava.io.tmpdir="+str(java_tmp),
                  "-cp",str(jar),"-d",str(classes),str(source)],work/"compile.log",60)
        if code!=0:raise RuntimeError("official API compilation blocked")
        code,log=isolated_run(work,wrapper,home,[java,"-Xmx3g","-Duser.home="+str(home),
                    "-Djava.io.tmpdir="+str(java_tmp),"-cp",str(classes)+":"+str(jar),
                    "OfflineIpaProfileValidator",str(fixtures),str(outputs),str(txcache)],
                    work/"validate.log",240)
        verify_working(master,cache,original,original_dirs,packages)
        assert code==0,"official engine blocked"
        assert "ENGINE_FHIR_VERSION 4.0.1" in log and "ENGINE_PACKAGES " in log and "No Terminology Server" in log
        assert not re.search(r"Installing .+#|Unable to resolve package|Failed to determine latest version|Error fetching ",log)
        assert {p.name for p in outputs.iterdir()}=={n+".outcome.json" for n in names}
        reports={}
        for n in names:
            path=outputs/(n+".outcome.json")
            assert 0<path.stat().st_size<=1024**2
            obj=json.loads(path.read_bytes())
            assert obj["resourceType"]=="OperationOutcome" and obj["issue"]
            issues=obj["issue"]
            sev={s:sum(i.get("severity")==s for i in issues) for s in ("fatal","error","warning","information")}
            assert sum(sev.values())==len(issues),"unsupported R4 severity"
            reports[n]={"sha256":sha(path),"severities":sev,"issues":issues}
            print("PROFILE_REPORT "+json.dumps({"case":n,**reports[n]},sort_keys=True),flush=True)
            config={"case":n,"profile":extra["profile"],"profile_mode":"base_no_profile_claim" if n.startswith("Base") else "versioned_meta_profile",
                    "input_sha256":sha(fixtures/(n+".json")),"outcome_sha256":sha(path),
                    "validator":"HL7 Validator","validator_version":"7.0.11","validator_jar_sha256":JAR_SHA,
                    "java_driver_sha256":sha(source),"package_sha256":{k+"#"+v:p["sha256"] for (k,v),p in entries.items()},
                    "no_terminology_server":True,"network_namespace_verified":True}
            (configs/(n+".configuration.json")).write_bytes(json.dumps(config,sort_keys=True,separators=(",",":")).encode())
        errors=lambda n:sum(reports[n]["severities"][k] for k in ("fatal","error"))
        assert errors("BaseMissingIdentifier")==0 and errors("ProfilePositive")==0 and errors("ProfileMissingIdentifier")>0
        diag=" ".join(json.dumps(i).lower() for i in reports["ProfileMissingIdentifier"]["issues"] if i["severity"] in ("fatal","error"))
        assert "identifier" in diag and re.search(r"minimum|required|min(?:imum)? cardinality",diag),diag
        r_offline(qa/"intake.R",fixtures,outputs,configs)
        print("PROFILE_DIFFERENTIAL_PASS base missing identifier accepted, IPA positive accepted, same omission with declared IPA profile rejected; exact intake binding",flush=True)
if __name__=="__main__":main()
