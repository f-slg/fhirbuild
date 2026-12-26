// QA-only native R bridge. Unsafe is confined to borrowed-buffer ABI boundary.
// No R API, ownership transfer, global state or worker thread.
use std::{slice,panic::{catch_unwind,AssertUnwindSafe}};
const MAX_KEYS:usize=200_000;
const MAX_REFS:usize=400_000;
const MAX_BYTES:usize=64*1024*1024;
const MAX_STRING:usize=384;
#[repr(C)]
#[derive(Clone,Copy)]
pub struct QaSlice{ptr:*const u8,len:usize}
const UNIQUE:i32=1;const DUP_KEY:i32=2;const INVALID_KEY:i32=3;const RESOLVED:i32=4;
const MISSING_SOURCE:i32=5;const DUP_SOURCE:i32=6;const INVALID_SOURCE:i32=7;
const MISSING_TARGET:i32=8;const DUP_TARGET:i32=9;const INVALID_TARGET:i32=10;const EXTERNAL:i32=11;
fn id_ok(s:&[u8])->bool{!s.is_empty()&&s.len()<=64&&s.iter().all(|b|b.is_ascii_alphanumeric()||*b==b'.'||*b==b'-')}
fn key_ok(s:&[u8])->bool {
    [b"Patient/".as_slice(),b"Encounter/",b"Observation/",b"Immunization/",b"DiagnosticReport/"]
      .iter().any(|&p|s.strip_prefix(p).is_some_and(id_ok))
}
fn ext_ok(s:&[u8])->bool{s.strip_prefix(b"https://example.invalid/external/").is_some_and(id_ok)}
fn count_key(keys:&[&[u8]],s:&[u8])->u8{
    let i=keys.partition_point(|&v|v<s);
    if keys.get(i)!=Some(&s){0}else if keys.get(i+1)==Some(&s){2}else{1}
}
fn key_state(keys:&[&[u8]],s:&[u8])->i32{
    if !key_ok(s){INVALID_KEY}else if count_key(keys,s)==2{DUP_KEY}else{UNIQUE}
}
fn ref_state(keys:&[&[u8]],s:&[u8],t:&[u8])->i32{
    if !key_ok(s){return INVALID_SOURCE;}
    match count_key(keys,s){0=>return MISSING_SOURCE,2=>return DUP_SOURCE,_=>()}
    if ext_ok(t){return EXTERNAL;}
    if !key_ok(t){return INVALID_TARGET;}
    match count_key(keys,t){0=>MISSING_TARGET,2=>DUP_TARGET,_=>RESOLVED}
}
// Safety: called only by validated C bridge. Pointer validity and lifetime
// for all borrowed arrays/string buffers must hold until return; output may
// not alias inputs. C roots the R arguments and PROTECTs output.
unsafe fn borrow_strings<'a>(a:&'a [QaSlice], total:&mut usize)->Result<Vec<&'a[u8]>,()>{
    let mut v=Vec::new();v.try_reserve_exact(a.len()).map_err(|_|())?;
    for x in a{
        if x.ptr.is_null()||x.len>MAX_STRING||x.len>MAX_BYTES-*total{return Err(());}
        let bytes=unsafe{slice::from_raw_parts(x.ptr,x.len)};
        if bytes.iter().any(|b|!(32..=126).contains(b)){return Err(());}
        *total+=x.len;v.push(bytes);
    }
    Ok(v)
}
fn resolve(keys:&[&[u8]],src:&[&[u8]],target:&[&[u8]],out:&mut[i32])->Result<(),()>{
    let mut sorted=Vec::new();sorted.try_reserve_exact(keys.len()).map_err(|_|())?;
    sorted.extend(keys.iter().copied().filter(|k|key_ok(k)));
    sorted.sort_unstable();
    for(i,k)in keys.iter().enumerate(){out[i]=key_state(&sorted,k);}
    for(i,(s,t))in src.iter().zip(target).enumerate(){out[keys.len()+i]=ref_state(&sorted,s,t);}
    Ok(())
}
#[no_mangle]
pub unsafe extern "C" fn qa_resolve_rust(k:*const QaSlice,nk:usize,s:*const QaSlice,
 t:*const QaSlice,nr:usize,out:*mut i32,nout:usize)->i32{
    if k.is_null()||s.is_null()||t.is_null()||out.is_null()||nk==0||nk>MAX_KEYS||nr>MAX_REFS||
       nk.checked_add(nr)!=Some(nout){return 2;}
    let result=catch_unwind(AssertUnwindSafe(||{
        let mut total=0usize;
        let k=unsafe{borrow_strings(slice::from_raw_parts(k,nk),&mut total)}?;
        let s=unsafe{borrow_strings(slice::from_raw_parts(s,nr),&mut total)}?;
        let t=unsafe{borrow_strings(slice::from_raw_parts(t,nr),&mut total)}?;
        let output=unsafe{slice::from_raw_parts_mut(out,nout)};
        resolve(&k,&s,&t,output)
    }));
    match result{Ok(Ok(()))=>0,_=>2}
}
