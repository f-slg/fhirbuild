"""QA-only controlled same-input normalized reference resolution, no clinical data."""
import collections, hashlib, json, os, pathlib, re, statistics, subprocess, tempfile
ROOT=pathlib.Path(__file__).resolve().parent
TYPES=("Patient","Encounter","Observation","Immunization","DiagnosticReport")
KEY=re.compile(r"(?:Patient|Encounter|Observation|Immunization|DiagnosticReport)/[A-Za-z0-9.-]{1,64}\Z")
EXTERNAL=re.compile(r"https://example[.]invalid/external/[A-Za-z0-9.-]{1,64}\Z")
def make(n):
    families=n//5
    def key(t,i):
        tag={"Patient":"p","Encounter":"e","Observation":"o","Immunization":"i","DiagnosticReport":"d"}[t]
        return f"{t}/synthetic-{tag}-{i:09d}"
    keys=[key(t,i) for t in TYPES for i in range(1,families+1)]
    links=[("Encounter","Patient"),("Observation","Patient"),("Observation","Encounter"),
           ("Immunization","Patient"),("Immunization","Encounter"),
           ("DiagnosticReport","Patient"),("DiagnosticReport","Encounter"),("DiagnosticReport","Observation")]
    edges=[(key(s,i),key(t,i)) for s,t in links for i in range(1,families+1)]
    return keys,edges
def wire(keys,edges):
    return ("".join(f"K\t{k}\n" for k in keys)+"".join(f"R\t{s}\t{t}\n" for s,t in edges)).encode("ascii")
def oracle(keys,edges):
    counts=collections.Counter(k for k in keys if KEY.fullmatch(k))
    def key_state(k):
        return "invalid_key" if not KEY.fullmatch(k) else "duplicate_key" if counts[k]>1 else "unique"
    def edge_state(s,t):
        if not KEY.fullmatch(s):return "invalid_source"
        if not counts[s]:return "missing_source"
        if counts[s]>1:return "duplicate_source"
        if EXTERNAL.fullmatch(t):return "external"
        if not KEY.fullmatch(t):return "invalid_target"
        if not counts[t]:return "missing_target"
        if counts[t]>1:return "duplicate_target"
        return "resolved"
    states=[key_state(k) for k in keys]; ed=[edge_state(s,t) for s,t in edges]
    out=("".join(f"K\t{i}\t{s}\n" for i,s in enumerate(states,1))+
         "".join(f"R\t{i}\t{s}\n" for i,s in enumerate(ed,1))).encode("ascii")
    return out,dict(collections.Counter(states+ed))
def sha(b):return hashlib.sha256(b).hexdigest()
def run(cmd,path,out,metrics=None):
    if metrics is not None:cmd=["/usr/bin/time","-f","%e\t%U\t%S\t%M","-o",str(metrics)]+cmd
    with out.open("wb") as f:
        p=subprocess.run([*cmd,str(path)],stdout=f,stderr=subprocess.PIPE,
                         timeout=90,check=False,env={**os.environ,"LC_ALL":"C"})
    return p
def main():
    exe=pathlib.Path(os.environ["QA_KERNEL_BIN"])
    variants={"R":["Rscript","--vanilla",str(ROOT/"resolve.R")],
              "C17":[str(exe/"resolve-c")],"Rust":[str(exe/"resolve-rust")]}
    sanitizer=[str(exe/"resolve-c-sanitized")]
    with tempfile.TemporaryDirectory(prefix="reference-kernel-") as d:
        folder=pathlib.Path(d); inp=folder/"input.tsv";out=folder/"output.tsv";metrics=folder/"time.tsv"
        # Explicit duplicate, invalid syntax, absent source or target, scope-limited external.
        ks=["Patient/DEMO-P","Observation/DEMO-O","Patient/DEMO-D","Patient/DEMO-D",
            "Patient/with space","Unknown/DEMO-X","Patient/DEMO-Q","Patient/"]
        refs=[("Observation/DEMO-O","Patient/DEMO-P"),("Observation/DEMO-O","Patient/DEMO-NO"),
              ("Observation/DEMO-O","Patient/DEMO-D"),("Patient/DEMO-D","Patient/DEMO-P"),
              ("Patient/DEMO-ABSENT","Patient/DEMO-P"),("Unknown/DEMO-X","Patient/DEMO-P"),
              ("Observation/DEMO-O","https://example.invalid/external/DEMO-EX"),
              ("Observation/DEMO-O","http://example.invalid/external/DEMO-EX"),
              ("Observation/DEMO-O","Patient/with space"),("Observation/DEMO-O",""),
              ("","Patient/DEMO-P"),("Patient/DEMO-Q","Patient/DEMO-Q"),
              ("Patient/"+"x"*65,"Patient/DEMO-P")]
        expected,counts=oracle(ks,refs);inp.write_bytes(wire(ks,refs))
        adversarial_sha=sha(expected)
        for name,cmd in [*variants.items(),("C17-sanitized",sanitizer)]:
            p=run(cmd,inp,out)
            assert p.returncode==0 and out.read_bytes()==expected,(name,p.returncode,p.stderr.decode(errors="replace")[:300])
        malformed=[b"",b"K\tPatient/DEMO-P",b"K\tPatient/DEMO-P\r\n",
                   b"K\tPatient/DEMO-\x00P\n",b"K\tPatient/DEMO-\xc3\xa9\n",
                   b"K\tPatient/DEMO-P\tEXTRA\n",b"K\tPatient/DEMO-P\n\n",
                   b"K\tPatient/DEMO-P\nR\tPatient/DEMO-P\n",
                   b"R\tPatient/DEMO-P\tPatient/DEMO-Q\nK\tPatient/DEMO-P\n",
                   b"K\tPatient/DEMO-P\nR\tPatient/DEMO-P\tPatient/DEMO-P\nK\tPatient/DEMO-Q\n",
                   b"K\t"+b"A"*385+b"\n"]
        for raw in malformed:
            inp.write_bytes(raw)
            for name,cmd in [*variants.items(),("C17-sanitized",sanitizer)]:
                p=run(cmd,inp,out)
                assert p.returncode!=0 and out.stat().st_size==0,(name,p.returncode)
                # Sanitizer findings are failures, not expected parser rejection.
                assert b"ERROR: AddressSanitizer" not in p.stderr and b"runtime error:" not in p.stderr,name
        print("ADVERSARIAL",json.dumps({"keys":len(ks),"refs":len(refs),"counts":counts,
              "output_sha256":adversarial_sha,"malformed_cases":len(malformed),"sanitizer":"passed"},sort_keys=True),flush=True)
        for n in (10000,100000):
            keys,edges=make(n);src=wire(keys,edges);expected,counts=oracle(keys,edges);inp.write_bytes(src)
            assert counts=={"unique":n,"resolved":n//5*8}
            runs=collections.defaultdict(list)
            for replicate,order in enumerate((("R","C17","Rust"),("Rust","C17","R")),1):
                for name in order:
                    p=run(variants[name],inp,out,metrics)
                    assert p.returncode==0,(name,p.returncode,p.stderr.decode(errors="replace")[:300])
                    result=out.read_bytes()
                    assert result==expected,(n,name,sha(result),sha(expected))
                    wall,user,system,rss=metrics.read_text().strip().split("\t")
                    measured={"language":name,"replicate":replicate,"resources":n,
                        "references":len(edges),"wall_s":float(wall),"user_s":float(user),
                        "sys_s":float(system),"peak_rss_kib":int(rss)}
                    runs[name].append(measured)
                    print("RUN",json.dumps(measured,sort_keys=True),flush=True)
            summary={name:{k:statistics.median(x[k] for x in rows)
                     for k in ("wall_s","user_s","sys_s","peak_rss_kib")}for name,rows in runs.items()}
            print("PARITY",json.dumps({"resources":n,"references":len(edges),"input_bytes":len(src),
                   "output_bytes":len(expected),"input_sha256":sha(src),"output_sha256":sha(expected),
                   "counts":counts,"median":summary},sort_keys=True),flush=True)
if __name__=="__main__":main()
