import json, subprocess, sys, hashlib

binary = sys.argv[1]
def fixture(trigger="A01", classification="I"):
    msh = r"MSH|^~\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^"+trigger+"^ADT_A01|DEMO-MSG|T|2.5.1"
    evn = "EVN|"+trigger+"|20261226"
    pid = r"PID|1||DEMO-P^^^DEMO^MR||Demo\F\Family^DemoGiven||20000229|F"
    pv1 = "PV1|" + "|".join(["1",classification]+[""]*16+["DEMO-V^^^DEMO^VN"])
    return "\r".join([msh,evn,pid,pv1])+"\r"

def run(msg):
    return subprocess.run([binary],input=msg,text=True,capture_output=True)
def assert_ok(msg,status,code):
    p=run(msg)
    assert p.returncode==0,p.stderr
    assert p.stderr==""
    out=json.loads(p.stdout)
    assert out["input_sha256"]==hashlib.sha256(msg.encode()).hexdigest()
    assert out["target"]=="4.0.1" and out["unmapped"]==[]
    b=out["bundle"]; assert b["type"]=="collection"
    assert len(b["entry"])==2
    patient,enc=(o["resource"] for o in b["entry"])
    assert patient=={"resourceType":"Patient","id":"DEMO-P","identifier":[{"system":"https://example.invalid/patient-id","value":"DEMO-P"}],"name":[{"family":"Demo|Family","given":["DemoGiven"]}],"birthDate":"2000-02-29","gender":"female"}
    assert enc=={"resourceType":"Encounter","id":"DEMO-V","identifier":[{"system":"https://example.invalid/visit-id","value":"DEMO-V"}],"status":status,"class":{"system":"http://terminology.hl7.org/CodeSystem/v3-ActCode","code":code},"subject":{"reference":"Patient/DEMO-P"}}
    assert b["entry"][0]["fullUrl"].endswith(enc["subject"]["reference"])
    assert p.stdout==run(msg).stdout
def reject(msg,code):
    p=run(msg)
    assert p.returncode==2 and p.stdout=="",p
    err=json.loads(p.stderr)
    assert err["error"]==code,err
    assert "DemoGiven" not in p.stderr and "DEMO-P" not in p.stderr

a=fixture()
assert_ok(a,"in-progress","IMP")
assert_ok(fixture("A04","O"),"planned","AMB")
reject(a.replace("A01","A03"),"unsupported_event")
reject(a.replace("2.5.1","2.7"),"unsupported_version")
reject(a.replace("ADT_A01","ADT_A08"),"unsupported_structure")
reject(a.replace("|T|2.5.1","|P|2.5.1"),"synthetic_scope")
reject(a.replace("20000229","19000229"),"invalid_date")
reject(a.replace("20000229",'""'),"explicit_null")
reject(a.replace("20000229|F","20000229|X"),"unmapped_gender")
reject(a.replace("^^^DEMO^MR","^^^DEMO^MR~DEMO-X"),"unsupported_repetition")
reject(a.replace("DemoGiven","DemoGiven^Middle"),"unsupported_component")
reject(a.replace("20000229|F","20000229|F|OTHER"),"unmapped_field")
reject(a.replace("PV1|1|I","PV1|1|O"),"unsupported_class")
reject(a.replace("DEMO-V^^^DEMO^VN",""),"missing_required")
reject(a+"ZXX|1\r","unsupported_segment_sequence")
reject(a.replace("EVN|A01","EVN|A04"),"event_mismatch")
print("16 CLI contract cases passed")
