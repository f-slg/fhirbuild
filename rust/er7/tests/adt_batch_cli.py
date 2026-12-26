import hashlib
import io
import json
import struct
import subprocess
import sys

binary = sys.argv[1]
IN = b"FBADT-BATCH-V1\n"
OUT = b"FBADT-RESULT-V1\n"

def fixture(i, trigger="A01", classification="I"):
    msh = r"MSH|^~\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^"+trigger+f"^ADT_A01|DEMO-M{i}|T|2.5.1"
    evn = "EVN|"+trigger+"|20261226"
    pid = f"PID|1||DEMO-P{i}^^^DEMO^MR||Demo\\F\\Family^DemoGiven||20000229|F"
    pv1 = "PV1|"+"|".join(["1",classification]+[""]*16+[f"DEMO-V{i}^^^DEMO^VN"])
    return ("\r".join([msh,evn,pid,pv1])+"\r").encode()

def frame(messages):
    return IN+struct.pack(">I", len(messages))+b"".join(
        struct.pack(">I",len(m))+m for m in messages)

def call(payload, batch=True):
    return subprocess.run([binary]+(["--batch-v1"] if batch else []),
                          input=payload,capture_output=True,timeout=10)

def decode(data, messages):
    f=io.BytesIO(data)
    assert f.read(len(OUT))==OUT
    count,=struct.unpack(">I",f.read(4))
    assert count==len(messages)
    result=[]
    for message in messages:
        flag=f.read(1)
        assert flag in (b"\x00",b"\x01")
        assert f.read(32)==hashlib.sha256(message).digest()
        n,=struct.unpack(">I",f.read(4))
        assert 0<n<=4*1024*1024
        payload=f.read(n)
        assert len(payload)==n and payload.endswith(b"\n")
        json.loads(payload)
        result.append((flag,payload))
    assert f.read()==b""
    return result

msgs=[fixture(1),fixture(2,"A04","O"),
      fixture(3).replace(b"20000229",b"19000229"),
      fixture(4).replace(b"A01",b"A03"), fixture(5)+b"\0",
      fixture(6)+fixture(7)]
f=frame(msgs)
run=call(f)
assert run.returncode==0 and not run.stderr,run.stderr
assert run.stdout==call(f).stdout
for (flag,payload),message in zip(decode(run.stdout,msgs),msgs):
    one=call(message,batch=False)
    assert (one.returncode in (0,2))
    assert flag==(b"\x00" if one.returncode==0 else b"\x01")
    assert payload==(one.stdout if one.returncode==0 else one.stderr)
    if flag==b"\x01":
        assert b"DemoGiven" not in payload and b"DEMO-P" not in payload
bad=[
    b"invalid"+f, IN+struct.pack(">I",0),
    IN+struct.pack(">I",1001),
    IN+struct.pack(">II",1,0),
    IN+struct.pack(">II",1,1048577),
    f[:-1],f+b"trailing",
    IN+struct.pack(">I",1)+b"\x00\x00",
    frame([b"x"*1048576]*17),
]
for malformed in bad:
    fail=call(malformed)
    assert fail.returncode==2 and fail.stdout==b"", (fail.returncode,fail.stderr)
    assert json.loads(fail.stderr)["error"].startswith("batch_")
print("Native framed parity, deterministic replay, malformed/aggregate framing rejection: PASS")
