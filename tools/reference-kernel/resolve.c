/* QA-only synthetic normalized reference kernel; no FHIR parsing or ABI. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <stdbool.h>
#define MAX_BYTES (64u*1024u*1024u)
#define MAX_KEYS 200000u
#define MAX_REFS 400000u
#define MAX_LINE 384u
typedef struct { char *source,*target; } edge;
static bool id_ok(const char *s) {
    size_t n=strlen(s); if(!n||n>64u)return false;
    for(size_t i=0;i<n;i++){
        unsigned char c=(unsigned char)s[i];
        if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='.'||c=='-'))return false;
    }
    return true;
}
static bool key_ok(const char *s){
    static const char *types[]={"Patient/","Encounter/","Observation/","Immunization/","DiagnosticReport/"};
    for(size_t i=0;i<sizeof(types)/sizeof(types[0]);i++){
        size_t n=strlen(types[i]); if(strncmp(s,types[i],n)==0)return id_ok(s+n);
    } return false;
}
static bool external_ok(const char *s){
    const char *p="https://example.invalid/external/"; size_t n=strlen(p);
    return strncmp(s,p,n)==0&&id_ok(s+n);
}
static int cmp(const void *a,const void *b){
    return strcmp(*(char * const *)a,*(char * const *)b);
}
static unsigned count_key(char **sorted,size_t n,const char *key){
    size_t lo=0,hi=n;
    while(lo<hi){size_t mid=lo+(hi-lo)/2u;if(strcmp(sorted[mid],key)<0)lo=mid+1u;else hi=mid;}
    if(lo==n||strcmp(sorted[lo],key)!=0)return 0u;
    return (lo+1u<n&&strcmp(sorted[lo+1u],key)==0)?2u:1u;
}
static const char *kstatus(char **sorted,size_t n,const char *s){
    if(!key_ok(s))return "invalid_key";
    return count_key(sorted,n,s)==2u?"duplicate_key":"unique";
}
static const char *rstatus(char **sorted,size_t n,const edge *e){
    if(!key_ok(e->source))return "invalid_source";
    unsigned c=count_key(sorted,n,e->source);
    if(!c)return "missing_source";
    if(c==2u)return "duplicate_source";
    if(external_ok(e->target))return "external";
    if(!key_ok(e->target))return "invalid_target";
    c=count_key(sorted,n,e->target);
    return c==0u?"missing_target":c==2u?"duplicate_target":"resolved";
}
int main(int argc,char **argv){
    if(argc!=2)return 2;
    FILE *f=fopen(argv[1],"rb"); if(!f)return 2;
    char *buf=NULL,**keys=NULL,**sorted=NULL; edge *refs=NULL;
    int result=2; size_t nk=0,nr=0,ns=0;
    if(fseek(f,0,SEEK_END)!=0)goto done;
    long len=ftell(f); if(len<=0||(unsigned long)len>MAX_BYTES)goto done;
    if(fseek(f,0,SEEK_SET)!=0)goto done;
    size_t size=(size_t)len;
    /* Bounded fixed maxima and verified size arithmetic before allocation. */
    if(size==SIZE_MAX||MAX_KEYS>SIZE_MAX/sizeof(*keys)||MAX_REFS>SIZE_MAX/sizeof(*refs))goto done;
    buf=malloc(size+1u);keys=malloc(MAX_KEYS*sizeof(*keys));
    sorted=malloc(MAX_KEYS*sizeof(*sorted));refs=malloc(MAX_REFS*sizeof(*refs));
    if(!buf||!keys||!sorted||!refs)goto done;
    if(fread(buf,1,size,f)!=size||fgetc(f)!=EOF||ferror(f)||buf[size-1u]!='\n')goto done;
    buf[size]='\0';
    for(size_t i=0;i<size;i++){
        unsigned char ch=(unsigned char)buf[i];
        if(ch!='\t'&&ch!='\n'&&(ch<32u||ch>126u))goto done;
    }
    char *p=buf,*end=buf+size;
    while(p<end){
        char *nl=memchr(p,'\n',(size_t)(end-p));
        if(!nl||(size_t)(nl-p)>MAX_LINE||(nl-p)<2)goto done;
        *nl='\0'; if(p[1]!='\t')goto done;
        char *first=p+2;
        if(p[0]=='K'){
            if(nr||nk>=MAX_KEYS||strchr(first,'\t'))goto done;
            keys[nk++]=first;if(key_ok(first))sorted[ns++]=first;
        }else if(p[0]=='R'){
            char *tab=strchr(first,'\t');
            if(!nk||nr>=MAX_REFS||!tab||strchr(tab+1,'\t'))goto done;
            *tab='\0';refs[nr++]=(edge){first,tab+1};
        }else goto done;
        p=nl+1;
    }
    if(!nk)goto done;
    qsort(sorted,ns,sizeof(*sorted),cmp);
    for(size_t i=0;i<nk;i++)if(printf("K\t%zu\t%s\n",i+1u,kstatus(sorted,ns,keys[i]))<0)goto done;
    for(size_t i=0;i<nr;i++)if(printf("R\t%zu\t%s\n",i+1u,rstatus(sorted,ns,&refs[i]))<0)goto done;
    if(fflush(stdout)!=0)goto done;
    result=0;
done:
    free(refs);free(sorted);free(keys);free(buf);fclose(f);
    return result;
}
