/* Test exact C kernel source independent of R runtime (not sanitizer of R ABI). */
#include <assert.h>
#include "kernel.h"
#define S(s) {(const unsigned char *)(s),sizeof(s)-1u}
int main(void){
  qa_slice keys[]={S("Patient/DEMO-P"),S("Observation/DEMO-O"),S("Patient/DEMO-D"),S("Patient/DEMO-D"),S("Patient/bad id")};
  qa_slice src[]={S("Observation/DEMO-O"),S("Observation/DEMO-O"),S("Patient/DEMO-D"),S("Observation/DEMO-O")};
  qa_slice target[]={S("Patient/DEMO-P"),S("Patient/DEMO-D"),S("Patient/DEMO-P"),S("https://example.invalid/external/DEMO")};
  qa_slice sorted[5];int out[9];
  assert(resolve_c_kernel(keys,5,src,target,4,sorted,5,out,9));
  const int expected[]={UNIQUE,UNIQUE,DUP_KEY,DUP_KEY,INVALID_KEY,RESOLVED,DUP_TARGET,DUP_SOURCE,EXTERNAL};
  for(size_t i=0;i<9;i++)assert(out[i]==expected[i]);
  assert(!resolve_c_kernel(keys,5,src,target,4,sorted,4,out,9));
  assert(!resolve_c_kernel(keys,5,src,target,4,sorted,5,out,8));
  assert(!resolve_c_kernel(keys,MAX_KEYS+1u,src,target,4,sorted,5,out,9));
  target[0]=(qa_slice){(const unsigned char*)"\n",1};
  assert(!resolve_c_kernel(keys,5,src,target,4,sorted,5,out,9));
  target[0]=(qa_slice){NULL,1};
  assert(!resolve_c_kernel(keys,5,src,target,4,sorted,5,out,9));
  return 0;
}
