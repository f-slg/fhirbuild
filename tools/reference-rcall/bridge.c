/* QA-only, caller R owns all strings and result. No workers/R API in Rust. */
#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include "kernel.h"
_Static_assert(sizeof(int)==sizeof(int32_t),"C int must match Rust i32");
extern int qa_resolve_rust(const qa_slice *,size_t,const qa_slice *,const qa_slice *,size_t,int *,size_t);
static bool plain_character(SEXP x){return TYPEOF(x)==STRSXP&&R_getAttribCount(x)==0;}
static void copy_slices(SEXP x,qa_slice *out,size_t n,size_t *total,SEXP roots,size_t offset){
    for(size_t i=0;i<n;i++){
        SEXP ch=PROTECT(STRING_ELT(x,(R_xlen_t)i));
        if(ch==NA_STRING)Rf_error("invalid_normalized_input");
        int len=LENGTH(ch);
        if(len<0||(size_t)len>MAX_STRING)Rf_error("invalid_normalized_input");
        qa_slice s={(const unsigned char *)CHAR(ch),(size_t)len};
        if(!admissible(s)||s.len>MAX_BYTES-*total)Rf_error("invalid_normalized_input");
        /* Root materialized ALTREP strings explicitly before keeping pointers. */
        SET_STRING_ELT(roots,(R_xlen_t)(offset+i),ch);
        *total+=s.len;out[i]=s;
        UNPROTECT(1);
    }
}
static SEXP run(SEXP keys,SEXP src,SEXP target,bool rust){
    if(!plain_character(keys)||!plain_character(src)||!plain_character(target))
        Rf_error("invalid_normalized_input");
    R_xlen_t nkx=XLENGTH(keys),nrx=XLENGTH(src);
    if(nkx<1||nkx>MAX_KEYS||nrx>MAX_REFS||nrx!=XLENGTH(target))
        Rf_error("invalid_normalized_input");
    size_t nk=(size_t)nkx,nr=(size_t)nrx;
    if(nr>(SIZE_MAX-nk)/2u||nk>SIZE_MAX/sizeof(qa_slice)||nr>SIZE_MAX/sizeof(qa_slice))
        Rf_error("invalid_normalized_input");
    /* R_alloc transient storage is reclaimed when .Call exits. For zero refs
       use one descriptor to satisfy the non-null FFI slice contract. */
    qa_slice *k=(qa_slice *)R_alloc(nk,sizeof(qa_slice));
    qa_slice *s=(qa_slice *)R_alloc(nr?nr:1u,sizeof(qa_slice));
    qa_slice *t=(qa_slice *)R_alloc(nr?nr:1u,sizeof(qa_slice));
    SEXP roots=PROTECT(Rf_allocVector(STRSXP,(R_xlen_t)(nk+2u*nr)));
    size_t total=0;
    copy_slices(keys,k,nk,&total,roots,0u);copy_slices(src,s,nr,&total,roots,nk);
    copy_slices(target,t,nr,&total,roots,nk+nr);
    SEXP ans=PROTECT(Rf_allocVector(INTSXP,(R_xlen_t)(nk+nr)));
    int *out=INTEGER(ans);
    if(rust) {
        if(qa_resolve_rust(k,nk,s,t,nr,out,nk+nr)!=0)Rf_error("native_reference_failure");
    } else {
        qa_slice *sorted=(qa_slice *)R_alloc(nk,sizeof(qa_slice));
        if(!resolve_c_kernel(k,nk,s,t,nr,sorted,nk,out,nk+nr))Rf_error("native_reference_failure");
    }
    UNPROTECT(2);
    return ans;
}
SEXP qa_resolve_c(SEXP keys,SEXP src,SEXP target){return run(keys,src,target,false);}
SEXP qa_resolve_r(SEXP keys,SEXP src,SEXP target){return run(keys,src,target,true);}
static const R_CallMethodDef methods[]={
    {"qa_resolve_c",(DL_FUNC)&qa_resolve_c,3},
    {"qa_resolve_r",(DL_FUNC)&qa_resolve_r,3},
    {NULL,NULL,0}
};
void R_init_referenceqa(DllInfo *dll){
    R_registerRoutines(dll,NULL,methods,NULL,NULL);
    R_useDynamicSymbols(dll,FALSE);
    R_forceSymbols(dll,TRUE);
}
