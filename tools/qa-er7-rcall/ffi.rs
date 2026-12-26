// QA-only borrowed-buffer ABI; included after exact original CLI converter prefix.
// C bridge owns both buffers; no Rust allocation is handed across the boundary.
#[no_mangle]
pub unsafe extern "C" fn qa_er7_convert(input:*const u8,len:usize,mode:i32,
    output:*mut u8,cap:usize,written:*mut usize)->i32 {
    const OUT:usize=4*1024*1024;
    let limit=match mode {0=>1024*1024,1=>65_536,_=>return 2};
    if input.is_null()||output.is_null()||written.is_null()||len==0||len>limit||cap!=OUT {
        return 2;
    }
    // Safety: only called by C with live R-rooted raw input and independent
    // caller-owned output allocation of the checked capacity. No pointer
    // escapes; no R API calls, threads, subprocesses or network.
    let result=std::panic::catch_unwind(std::panic::AssertUnwindSafe(||{
        let bytes=unsafe{std::slice::from_raw_parts(input,len)};
        let converted=if mode==0{convert(bytes,Limits::default())}
                      else{convert_oru(bytes,Limits::default())};
        let (status,text)=match converted{Ok(t)=>(0,t),Err(t)=>(1,t)};
        let raw=text.as_bytes();
        if raw.is_empty()||raw.len()>cap||(status==1&&raw.len()>8192){return 2;}
        unsafe{
          std::ptr::copy_nonoverlapping(raw.as_ptr(),output,raw.len());
          *written=raw.len();
        }
        status
    }));
    match result{Ok(status)=>status,Err(_)=>2}
}
