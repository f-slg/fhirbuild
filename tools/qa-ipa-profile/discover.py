"""Discover only extra exact official packages for published IPA STU1 Patient.
No validation yet, no redistributing packages or acquiring licensed vocabularies.
"""
import hashlib,json,os,pathlib,sys,tarfile,tempfile
core=pathlib.Path(os.environ["QA_VALIDATOR_SOURCE"])
sys.path.insert(0,str(core/"tools"))
from validator_cache_discovery import download,inspect,exact,MAX_TOTAL,MAX_PACKAGES
lock=json.loads((core/"docs/validator-r4-observed-cache.json").read_bytes())
known={(p["name"],p["version"]):p for p in lock["packages"]}
assert lock["count"]==5 and len(known)==5
pending=[("hl7.fhir.uv.ipa","1.0.0")]
observed={};total=lock["total_compressed_bytes"];profile=None
with tempfile.TemporaryDirectory(prefix="ipa-package-metadata-") as tmp:
    while pending:
        name,version=exact(*pending.pop(0))
        if (name,version) in known or (name,version) in observed:continue
        if len(known)+len(observed)>=MAX_PACKAGES:raise ValueError("package cap")
        path=pathlib.Path(tmp)/"package.tgz"
        download(f"https://packages2.fhir.org/packages/{name}/{version}",path,MAX_TOTAL-total)
        deps,count,expanded=inspect(path,name,version)
        with path.open("rb") as f:digest=hashlib.file_digest(f,"sha256").hexdigest()
        item={"name":name,"version":version,"sha256":digest,"bytes":path.stat().st_size,
              "dependencies":[list(x) for x in deps],"members":count,"expanded_bytes":expanded}
        print("EXTRA_OBSERVED "+json.dumps(item,sort_keys=True),flush=True)
        observed[(name,version)]=item;total+=item["bytes"];pending.extend(deps)
        if name=="hl7.fhir.uv.ipa":
            with tarfile.open(path,"r:gz") as tar:
                raw=tar.extractfile("package/StructureDefinition-ipa-patient.json").read()
            sd=json.loads(raw)
            assert sd["resourceType"]=="StructureDefinition" and sd["type"]=="Patient"
            assert sd["url"]=="http://hl7.org/fhir/uv/ipa/StructureDefinition/ipa-patient"
            assert sd["version"]=="1.0.0" and sd["baseDefinition"]=="http://hl7.org/fhir/StructureDefinition/Patient"
            rows=[e for e in sd["snapshot"]["element"] if e["path"]=="Patient.identifier"]
            assert len(rows)==1 and rows[0]["min"]==1
            profile={"url":sd["url"],"version":sd["version"],"sha256":hashlib.sha256(raw).hexdigest(),
                     "fhir_version":"4.0.1","identifier_min":rows[0]["min"]}
            print("PROFILE_OBSERVED "+json.dumps(profile,sort_keys=True),flush=True)
        path.unlink()
assert profile and all(tuple(d) in known or tuple(d) in observed for p in observed.values() for d in p["dependencies"])
print("IPA_CLOSURE "+json.dumps({"profile":profile,"packages":list(observed.values()),
           "total_count":len(known)+len(observed),"total_bytes":total},sort_keys=True),flush=True)
