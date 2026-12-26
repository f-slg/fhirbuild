import decimal,hashlib,json,subprocess,sys
runner=sys.argv[1]
def obx(i,kind,code,sub,value,unit="",status="F"):
    return "OBX|"+"|".join([str(i),kind,code,sub,value,unit,"","","","",status])
def fixture(value="12.50"):
    rows=[r"MSH|^~\&|DEMO|DEMO|DEMO|DEMO|20261226||ORU^R01^ORU_R01|DEMO-M|T|2.5.1",
          "PID|1||DEMO-P^^^DEMO^MR",
          "OBR|1||DEMO-ORDER^DEMO|DEMO-LAB^Demo lab panel^L",
          obx(1,"NM","2345-7^Glucose^LN","DEMO-O1",value,"mg/dL^mg/dL^UCUM"),
          obx(2,"ST","DEMO-COMMENT^Demo comment^L","DEMO-O2","Demo text result")]
    return ("\r".join(rows)+"\r").encode("ascii")
def call(msg,mode=True):
    return subprocess.run([runner]+(["--oru-r4-v1"] if mode else []),input=msg,capture_output=True,timeout=10)
for val in ["12.50","9007199254740993.01","0"]:
    msg=fixture(val)
    result=call(msg)
    assert result.returncode==0 and not result.stderr,(result.returncode,result.stderr)
    assert result.stdout==call(msg).stdout
    data=json.loads(result.stdout,parse_float=decimal.Decimal)
    assert data["input_sha256"]==hashlib.sha256(msg).hexdigest()
    assert data["target"]=="4.0.1"
    entries=data["bundle"]["entry"]
    assert [x["resource"]["resourceType"] for x in entries]==["Patient","Observation","Observation"]
    p,n,t=[x["resource"] for x in entries]
    assert p["id"]=="DEMO-P"
    assert n["valueQuantity"]["value"]==decimal.Decimal(val)
    assert b'"value":'+val.encode() in result.stdout
    assert n["valueQuantity"]["code"]=="mg/dL" and n["code"]["coding"][0]["system"]=="http://loinc.org"
    assert t["valueString"]=="Demo text result"
    for obs,code,sub in [(n,"2345-7","DEMO-O1"),(t,"DEMO-COMMENT","DEMO-O2")]:
        key=f"DEMO-ORDER|{code}|{sub}"
        expected="DEMO-"+hashlib.sha256(key.encode()).hexdigest()[:59]
        assert obs["id"]==expected and obs["identifier"][0]["value"]==key
        assert obs["subject"]["reference"]=="Patient/DEMO-P" and obs["status"]=="final"
    assert n["id"]!=t["id"]
bad=[
 (fixture().replace(b"ORU_R01",b"ORU_R30"),"unsupported_structure"),
 (fixture().replace(b"2.5.1",b"2.7"),"unsupported_version"),
 (fixture().replace(b"|T|",b"|P|"),"synthetic_scope"),
 (fixture().replace(b"DEMO-P^^^DEMO^MR",b"REAL-P^^^DEMO^MR"),"unsupported_identifier"),
 (fixture().replace(b"DEMO-O2",b"DEMO-O1"),"duplicate_observation_id"),
 (fixture().replace(b"2345-7",b"99999-9"),"unsupported_observation_code"),
 (fixture().replace(b"mg/dL^mg/dL^UCUM",b"mmol/L^mmol/L^UCUM"),"unsupported_unit"),
 (fixture().replace(b"mg/dL^mg/dL^UCUM",b""),"unsupported_unit"),
 (fixture().replace(b"|F\r",b"|P\r"),"unsupported_result_status"),
 (fixture().replace(b"|F\r",b"|\r"),"unsupported_result_status"),
 (fixture().replace(b"|NM|",b"|SN|"),"unsupported_value_type"),
 (fixture().replace(b"12.50",b"012.50"),"unsupported_numeric_lexeme"),
 (fixture().replace(b"12.50",b"1e9"),"unsupported_numeric_lexeme"),
 (fixture().replace(b"12.50",b"12~13"),"unsupported_repetition"),
 (fixture().replace(b"12.50",b"-1.2"),"unsupported_numeric_lexeme"),
 (fixture().replace(b"12.50",b"1234567890123456789"),"unsupported_numeric_lexeme"),
 (fixture().replace(b"Demo text result",b"Demo\\F\\text"),"unsupported_escape_scope"),
 (fixture().replace(b"Demo text result",b"Patient data"),"unsupported_text_value"),
 (fixture().replace(b"Demo lab panel",b"Wrong panel"),"unsupported_order_code"),
 (fixture().replace(b"PID|1||",b"PID|1|DEMO-P|"),"unmapped_field"),
 (fixture()+b"NTE|1||Demo note\r","unsupported_segment_sequence"),
 (fixture().replace(b"OBX|2|",b"OBX|3|"),"invalid_set_id"),
 (fixture()[:-1],"unsupported_transport"),
 (fixture().replace(b"\r",b"\r\n"),"unsupported_transport"),
]
for msg,expected in bad:
    out=call(msg)
    assert out.returncode==2 and not out.stdout,(expected,out.returncode,out.stdout)
    assert json.loads(out.stderr)["error"]==expected,(expected,out.stderr)
    assert b"DEMO-P" not in out.stderr and b"Demo text result" not in out.stderr
assert call(fixture(),mode=False).returncode==2
print(f"ORU R4 CLI: 3 exact numeric lexical cases, text/identity/reference checks, {len(bad)} explicit refusals PASS")
