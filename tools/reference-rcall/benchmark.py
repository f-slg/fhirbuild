"""Run fresh R processes on same runner; each times actual in-process R entry."""
import hashlib,json,os,pathlib,statistics,subprocess,tempfile
ROOT=pathlib.Path(__file__).resolve().parent
EXPECTED={
 "adversarial":"ea8de1bcc8627b5ad83dd27f21211b5a858169e7370db6a35c15cd5ba10ab629",
 "10000":"e3e1fcb2f2ecea0916a44c08dd8da8232446b8479f6b40389963a3fcac69c4f1",
 "100000":"2c8a8c6127fbd794602b93da8e829f9826385b1bd58097b01f7f38541724b2da"}
records={}
with tempfile.TemporaryDirectory(prefix="rcall-native-") as td:
    root=pathlib.Path(td)
    for rep,order in enumerate((("R","C17","Rust"),("Rust","C17","R")),1):
        for name in order:
            d=root/f"{name}-{rep}";d.mkdir()
            cmd=["Rscript","--vanilla",str(ROOT/"benchmark.R"),name,os.environ["QA_RCALL_DLL"],str(d)]
            p=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=120,
                             env={**os.environ,"LC_ALL":"C"})
            assert p.returncode==0,(name,p.returncode,p.stderr.decode(errors="replace")[:1000],p.stdout.decode(errors="replace")[-1000:])
            for stem,expected in EXPECTED.items():
                data=(d/(stem+".tsv")).read_bytes()
                assert hashlib.sha256(data).hexdigest()==expected,(name,stem)
                if stem!="adversarial":
                    n=int(stem);lines=data.splitlines()
                    assert len(lines)==n+n//5*8
                    assert all(x.endswith(b"\tunique") for x in lines[:n])
                    assert all(x.endswith(b"\tresolved") for x in lines[n:])
            for line in p.stdout.decode().splitlines():
                if line.startswith("CONTROLS"):print(line,flush=True)
                if line.startswith("MEASURE\t"):
                    _,language,n,refs,nbytes,elapsed,user,sys,rss=line.split("\t")
                    row=dict(language=language,replicate=rep,resources=int(n),references=int(refs),
                             output_bytes=int(nbytes),wall_s=float(elapsed),user_s=float(user),
                             sys_s=float(sys),peak_rss_kib=int(float(rss)),output_sha256=EXPECTED[n])
                    assert language==name
                    records.setdefault((name,int(n)),[]).append(row)
                    print("RUN",json.dumps(row,sort_keys=True),flush=True)
    for n in (10000,100000):
        med={}
        for name in ("R","C17","Rust"):
            rows=records[(name,n)];assert len(rows)==2
            med[name]={k:statistics.median(x[k] for x in rows)
                for k in ("wall_s","user_s","sys_s","peak_rss_kib")}
        print("PARITY_MEDIAN",json.dumps(dict(resources=n,references=n//5*8,
                 output_sha256=EXPECTED[str(n)],median=med),sort_keys=True),flush=True)
print("R_CALL_PARITY exact prior CLI canonical hashes for 10k/100k and adversarial fixture; R API and output wire measured in process",flush=True)
