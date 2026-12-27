library(jsonlite)
args<-commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==1L,dir.exists(args[[1L]]))
dir<-args[[1L]]
profile<-"http://hl7.org/fhir/uv/ipa/StructureDefinition/ipa-patient|1.0.0"
# Original synthetic Patient content; no copied examples or coded clinical terminology.
patient<-list(resourceType="Patient",id="DEMO-P",active=TRUE,
              name=list(list(family="Demo",given=list("Fiction"))))
b<-function(p) list(resourceType="Bundle",type="collection",entry=list(list(
   fullUrl="https://example.invalid/fhir/Patient/DEMO-P",resource=p)))
yes<-patient
yes$meta<-list(profile=list(profile))
yes$identifier<-list(list(system="https://example.invalid/research-id",value="DEMO-P"))
missing<-yes;missing$identifier<-NULL
stopifnot(identical(missing[setdiff(names(missing),"meta")],patient))
cases<-list(BaseMissingIdentifier=b(patient),ProfilePositive=b(yes),ProfileMissingIdentifier=b(missing))
for(n in names(cases)){
  raw<-charToRaw(as.character(toJSON(cases[[n]],auto_unbox=TRUE,null="null")))
  writeBin(raw,file.path(dir,paste0(n,".json")))
}
