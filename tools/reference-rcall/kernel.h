#ifndef REFERENCE_QA_KERNEL_H
#define REFERENCE_QA_KERNEL_H
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
#define MAX_KEYS 200000u
#define MAX_REFS 400000u
#define MAX_BYTES (64u*1024u*1024u)
#define MAX_STRING 384u
typedef struct {const unsigned char *ptr; size_t len;} qa_slice;
enum {UNIQUE=1,DUP_KEY,INVALID_KEY,RESOLVED,MISSING_SOURCE,DUP_SOURCE,
      INVALID_SOURCE,MISSING_TARGET,DUP_TARGET,INVALID_TARGET,EXTERNAL};
static bool admissible(qa_slice s){
    if(!s.ptr||s.len>MAX_STRING)return false;
    for(size_t i=0;i<s.len;i++)if(s.ptr[i]<32u||s.ptr[i]>126u)return false;
    return true;
}
static bool id_ok(qa_slice s){
    if(!s.len||s.len>64u)return false;
    for(size_t i=0;i<s.len;i++){unsigned char c=s.ptr[i];
        if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='.'||c=='-'))return false;}
    return true;
}
static bool prefix_id(qa_slice s,const char *prefix){
    size_t n=strlen(prefix);
    return s.len>=n&&memcmp(s.ptr,prefix,n)==0&&id_ok((qa_slice){s.ptr+n,s.len-n});
}
static bool key_ok(qa_slice s){
    return prefix_id(s,"Patient/")||prefix_id(s,"Encounter/")||
           prefix_id(s,"Observation/")||prefix_id(s,"Immunization/")||
           prefix_id(s,"DiagnosticReport/");
}
static bool ext_ok(qa_slice s){return prefix_id(s,"https://example.invalid/external/");}
static int slice_cmp(qa_slice a,qa_slice b){
    size_t n=a.len<b.len?a.len:b.len;int v=memcmp(a.ptr,b.ptr,n);
    if(v)return v;
    return (a.len>b.len)-(a.len<b.len);
}
static int cmp(const void *a,const void *b){return slice_cmp(*(const qa_slice *)a,*(const qa_slice *)b);}
static unsigned count_key(const qa_slice *sorted,size_t n,qa_slice key){
    size_t lo=0,hi=n;
    while(lo<hi){size_t mid=lo+(hi-lo)/2u;if(slice_cmp(sorted[mid],key)<0)lo=mid+1u;else hi=mid;}
    if(lo==n||slice_cmp(sorted[lo],key))return 0u;
    return lo+1u<n&&!slice_cmp(sorted[lo+1u],key)?2u:1u;
}
static int key_state(const qa_slice *sorted,size_t n,qa_slice k){
    if(!key_ok(k))return INVALID_KEY;
    return count_key(sorted,n,k)==2u?DUP_KEY:UNIQUE;
}
static int ref_state(const qa_slice *sorted,size_t n,qa_slice s,qa_slice t){
    if(!key_ok(s))return INVALID_SOURCE;
    unsigned c=count_key(sorted,n,s);
    if(!c)return MISSING_SOURCE;
    if(c==2u)return DUP_SOURCE;
    if(ext_ok(t))return EXTERNAL;
    if(!key_ok(t))return INVALID_TARGET;
    c=count_key(sorted,n,t);
    return !c?MISSING_TARGET:c==2u?DUP_TARGET:RESOLVED;
}
/* All caller buffers must be valid for their declared bounds; no ownership
   transfer. Overflow and capacity checks before processing. */
static bool resolve_c_kernel(const qa_slice *keys,size_t nk,const qa_slice *src,
      const qa_slice *target,size_t nr,qa_slice *sorted,size_t sorted_cap,
      int *out,size_t out_cap){
    if(!keys||!src||!target||!sorted||!out||!nk||nk>MAX_KEYS||nr>MAX_REFS||
       nk>SIZE_MAX-nr||sorted_cap<nk||out_cap!=nk+nr)return false;
    size_t total=0,ns=0;
    for(size_t i=0;i<nk;i++){
        if(!admissible(keys[i])||keys[i].len>MAX_BYTES-total)return false;
        total+=keys[i].len;if(key_ok(keys[i]))sorted[ns++]=keys[i];
    }
    for(size_t i=0;i<nr;i++){
        if(!admissible(src[i])||!admissible(target[i])||src[i].len>MAX_BYTES-total)return false;
        total+=src[i].len;if(target[i].len>MAX_BYTES-total)return false;total+=target[i].len;
    }
    qsort(sorted,ns,sizeof(*sorted),cmp);
    for(size_t i=0;i<nk;i++)out[i]=key_state(sorted,ns,keys[i]);
    for(size_t i=0;i<nr;i++)out[nk+i]=ref_state(sorted,ns,src[i],target[i]);
    return true;
}
#endif
