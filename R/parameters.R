# A standalone operation payload; never a row resource, graph or REST write.
parameters_error <- function(reason,path) {
  fail("Unsupported or invalid synthetic R4 operation parameter.",
       "fhirbuild_parameters_error",code=reason,path=path)
}

#' Assemble a bounded synthetic R4 operation Parameters payload.
build_parameters <- function(model, parameters = list(), max_parameters = 1000L,
                             max_bytes = 1048576L) {
  reject <- parameters_error
  if (!inherits(model,"fhirbuild_core_model") || !identical(model$version,"4.0.1"))
    reject("unsupported_model","Parameters")
  limit <- function(x,max) is.numeric(x)&&length(x)==1L&&!is.na(x)&&is.finite(x)&&
    x==floor(x)&&x>0&&x<=max
  if (!limit(max_parameters,1000L)||!limit(max_bytes,1048576L))
    reject("invalid_limits","Parameters")
  # Require the exact installed, verified R4 base definition. Don't guess
  # choice names or silently treat a Parameters container as a row resource.
  schema <- build_core_elements(model,"Parameters")$elements
  field <- function(path,min,max,type=NULL) {
    i <- which(schema$path==path & is.na(schema$slice_name))
    if(length(i)!=1L||schema$min[[i]]!=min||schema$max[[i]]!=max||
       (!is.null(type)&&!type%in%schema$type_codes[[i]]))
      reject("unexpected_model_contract",path)
    i
  }
  field("Parameters.parameter",0L,"*","BackboneElement")
  field("Parameters.parameter.name",1L,"1","string")
  value_i <- field("Parameters.parameter.value[x]",0L,"1")
  field("Parameters.parameter.resource",0L,"1","Resource")
  field("Parameters.parameter.part",0L,"*")
  if(!isTRUE(schema$choice[[value_i]])) reject("unexpected_model_contract","Parameters.parameter.value[x]")
  declared <- schema$type_codes[[value_i]]
  supported <- c(valueString="string",valueBoolean="boolean",valueInteger="integer",
                 valueCode="code",valueId="id",valueUri="uri",valueDate="date")
  if(!all(unname(supported)%in%declared))
    reject("unsupported_model_choice","Parameters.parameter.value[x]")
  text_ok <- function(x) is_scalar_text(x)&&!is.object(x)&&is.null(names(x))&&
    nchar(x,type="bytes")<=16384L&&!grepl("[[:cntrl:]]",x)
  integer_ok <- function(x) is.numeric(x)&&!is.object(x)&&is.null(names(x))&&length(x)==1L&&
    !is.na(x)&&is.finite(x)&&x==floor(x)&&x>=-2147483648&&x<=2147483647
  count <- 0L
  total_bytes <- 0
  serialize <- function(x) as.character(jsonlite::toJSON(x,auto_unbox=TRUE,null="null",digits=NA))
  primitive <- function(x,type,path) {
    ok <- switch(type,string=text_ok(x),boolean=is.logical(x)&&!is.object(x)&&
      is.null(names(x))&&length(x)==1L&&!is.na(x),integer=integer_ok(x),
      code=text_ok(x)&&!grepl("^ | $|  ",x),
      id=text_ok(x)&&grepl("^[A-Za-z0-9.-]{1,64}$",x),
      uri=text_ok(x)&&grepl("^(https?://[^[:space:]]+|urn:[^[:space:]]+)$",x),
      date=text_ok(x)&&grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",x)&&
        isTRUE(tryCatch(identical(format(as.Date(x,format="%Y-%m-%d"),"%Y-%m-%d"),x),
                        error=function(e) FALSE)),FALSE)
    if(!isTRUE(ok)) reject("invalid_primitive",path)
  }
  walk <- function(items,path,nested=FALSE) {
    if(!is.list(items)||!is.null(names(items))||length(items)>max_parameters)
      reject("parameter_array_required",path)
    lapply(seq_along(items),function(i) {
      count <<- count+1L
      p <- paste0(path,"[",i-1L,"]")
      if(count>max_parameters) reject("parameter_count_limit",p)
      item <- items[[i]]
      if(!assembly_object(item)||!text_ok(item[["name"]])) reject("parameter_name_required",p)
      keys <- setdiff(names(item),"name")
      if(length(keys)!=1L) reject("parameter_exactly_one_payload",p)
      key <- keys[[1L]]
      val <- item[[key]]
      if(key=="part") {
        # R4 Parameters detailed descriptions limit part to one nested level.
        if(nested||!length(val)) reject("parameter_part_depth_or_empty",p)
        item[[key]] <- walk(val,paste0(p,".part"),TRUE)
      } else if(key=="resource") {
        # Embedded resources are limited to the existing, explicitly
        # synthetic separately model-checked structural assembler subset.
        result <- tryCatch(build_structural(model,val,strict=FALSE),
                           error=function(e) NULL)
        if(is.null(result)||!isTRUE(result$accepted))
          reject("unsupported_embedded_resource",p)
        item[[key]] <- result$resource
      } else {
        type <- unname(supported[key])
        if(length(type)!=1L||is.na(type)) reject("unsupported_value_choice",p)
        primitive(val,type,paste0(p,".",key))
      }
      # Count leaf payload bytes early. The entire container is separately
      # checked below, accounting for wrapper names and enclosing arrays.
      if(key!="part") {
        total_bytes <<- total_bytes+nchar(serialize(item),type="bytes")
        if(total_bytes>max_bytes) reject("parameter_byte_limit",p)
      }
      item
    })
  }
  items <- walk(parameters,"Parameters.parameter")
  resource <- if(length(items)) list(resourceType="Parameters",parameter=items)
    else list(resourceType="Parameters")
  json <- serialize(resource)
  if(nchar(json,type="bytes")>max_bytes) reject("parameter_byte_limit","Parameters")
  list(version="4.0.1",model_manifest=model$manifest_fingerprint,resource=resource,json=json,
       diagnostics=c("OperationDefinition name/type/cardinality not evaluated",
         "embedded resources restricted to synthetic structural subset",
         "no terminology/profile/clinical validation or reference resolution",
         "no server endpoint, execution or persistence"))
}
