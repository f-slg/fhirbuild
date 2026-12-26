/* QA-only registered R .Call, all storage R-owned and Rust returns no pointer. */
#define R_NO_REMAP
#include <R.h>
#include <Rversion.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#define ABI_CAP (4u*1024u*1024u)
_Static_assert(sizeof(int)==sizeof(int32_t),"C int/Rust i32 mismatch");
extern int qa_er7_convert(const unsigned char *,size_t,int,unsigned char *,size_t,size_t *);
/* R 4.6+ documents R_getAttribCount; older R use a base primitive
   rather than the removed/non-API ATTRIB or a partial attribute allowlist. */
static bool no_attributes(SEXP x){
#if R_VERSION >= R_Version(4,6,0)
    return R_getAttribCount(x)==0;
#else
    SEXP call=PROTECT(Rf_lang2(Rf_install("attributes"),x));
    SEXP attrs=PROTECT(Rf_eval(call,R_BaseEnv));
    bool empty=attrs==R_NilValue;
    UNPROTECT(2);
    return empty;
#endif
}
static SEXP run(SEXP bytes,SEXP mode){
    if(TYPEOF(bytes)!=RAWSXP||!no_attributes(bytes)||
       TYPEOF(mode)!=INTSXP||XLENGTH(mode)!=1||!no_attributes(mode))
        Rf_error("qa_invalid_input");
    int m=INTEGER(mode)[0];
    if(m!=0&&m!=1)Rf_error("qa_invalid_input");
    R_xlen_t n=XLENGTH(bytes);
    size_t limit=m==0?1024u*1024u:65536u;
    if(n<=0||(uint64_t)n>limit)Rf_error("qa_input_limit");
    /* Allocate bounded transient storage first, then borrow rooted raw input.
       No R allocation or native worker during the Rust call. */
    unsigned char *buffer=(unsigned char *)R_alloc(ABI_CAP,1);
    size_t written=0;
    int status=qa_er7_convert(RAW(bytes),(size_t)n,m,buffer,ABI_CAP,&written);
    if((status!=0&&status!=1)||written==0||written>ABI_CAP||
       (status==1&&written>8192u))Rf_error("qa_native_contract_failure");
    SEXP result=PROTECT(Rf_allocVector(VECSXP,2));
    SEXP stat=PROTECT(Rf_ScalarInteger(status));
    SEXP wire=PROTECT(Rf_allocVector(RAWSXP,(R_xlen_t)written));
    memcpy(RAW(wire),buffer,written);
    SET_VECTOR_ELT(result,0,stat);SET_VECTOR_ELT(result,1,wire);
    UNPROTECT(3);
    return result;
}
SEXP qa_er7_call(SEXP bytes,SEXP mode){return run(bytes,mode);}
static const R_CallMethodDef methods[]={{"qa_er7_call",(DL_FUNC)&qa_er7_call,2},{NULL,NULL,0}};
void R_init_er7qa(DllInfo *dll){
    R_registerRoutines(dll,NULL,methods,NULL,NULL);
    R_useDynamicSymbols(dll,FALSE);
    R_forceSymbols(dll,TRUE);
}
