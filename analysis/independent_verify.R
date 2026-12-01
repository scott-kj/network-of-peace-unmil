#!/usr/bin/env Rscript
# Independently verify the public data and dyad-independent analysis.
# Uses base-R graph algorithms and binomial GLMs, not ergm or saved model objects.
# Full dependent-model convergence and GOF require the separate diagnostics.
options(stringsAsFactors=FALSE,digits=16)
args<-commandArgs(TRUE)
value_arg<-function(name,default=NULL){
  key<-paste0("--",name);a<-grep(paste0("^",key,"="),args,value=TRUE);b<-which(args==key)
  if(length(a)+length(b)>1L)stop("Repeated argument: ",key)
  if(length(a))return(sub(paste0("^",key,"="),"",a))
  if(length(b)){if(b==length(args)||startsWith(args[b+1L],"--"))stop("Missing value: ",key);return(args[b+1L])}
  default
}
if("--help" %in% args){cat("Usage: Rscript --vanilla analysis/independent_verify.R [--results RUN-DIRECTORY] [--output DIRECTORY-UNDER-analysis/runs]\nAlways verifies the frozen inputs, all 351 actor-scale centralities and all nine Models 1-3 against expected/. Optional --results additionally checks completed Models 1-3 and available centralities in a new run. It never estimates a dependent ERGM or changes data/expected/manuscript. Requires existing jsonlite and digest. Receipts default to analysis/runs/independent_verification/.\n");quit(status=0L)}
script<-normalizePath(sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)),winslash="/",mustWork=TRUE)
public<-dirname(script)
extra_library<-Sys.getenv("NETWORK_OF_PEACE_R_LIBRARY","")
if(nzchar(extra_library)).libPaths(c(extra_library,.libPaths()))
suppressPackageStartupMessages({library(jsonlite);library(digest)})
if(.Platform$OS.type=="windows")invisible(Sys.setlocale("LC_CTYPE","English_United States.utf8"))
read<-function(path)read.csv(path,check.names=FALSE,fileEncoding="UTF-8-BOM")
hash<-function(path)digest::digest(file=path,algo="sha256")
qa<-value_arg("output",file.path(public,"runs","independent_verification"))
qa<-normalizePath(qa,winslash="/",mustWork=FALSE)
runs_prefix<-paste0(normalizePath(file.path(public,"runs"),winslash="/",mustWork=FALSE),"/")
if(!startsWith(tolower(qa),tolower(runs_prefix)))stop("Output must be inside ignored analysis/runs/.")
dir.create(qa,recursive=TRUE,showWarnings=FALSE)
receipt_path<-file.path(qa,"independent_verification.json")
results_arg<-value_arg("results")
verify_manifest<-function(base,name){
  path<-file.path(base,name);m<-read_json(path,simplifyVector=FALSE)
  prefix<-paste0(normalizePath(base,winslash="/",mustWork=TRUE),"/")
  for(z in m$files){
    target<-normalizePath(file.path(base,z$path),winslash="/",mustWork=TRUE)
    if(!startsWith(tolower(target),tolower(prefix)))stop("Manifest path escapes its directory: ",z$path)
    stopifnot(identical(hash(target),z$sha256),as.numeric(file.info(target)$size)==as.numeric(z$bytes))
  }
  m
}
main<-function(){
input_manifest<-verify_manifest(file.path(public,"data"),"input_manifest.json")
expected_manifest<-verify_manifest(file.path(public,"expected"),"expected_manifest.json")
input_hash<-hash(file.path(public,"data","input_manifest.json"))
stopifnot(identical(expected_manifest$input_manifest_sha256,input_hash),input_manifest$reference=="GOV",input_manifest$actors==117)
all_centrality<-read(file.path(public,"expected","centrality.csv"))
all_coefficients<-read(file.path(public,"expected","coefficients.csv"))
all_fits<-read(file.path(public,"expected","model_fit.csv"))
nodes <- read(file.path(public,"data","nodes.csv"))
stopifnot(nrow(nodes)==117L,!anyDuplicated(nodes$actor_id),sum(nodes$Mentions)==578L)
roles <- sort(unique(nodes$main_role_cameo))
stopifnot(length(roles)==14L,!"Unknown" %in% roles)
pairs <- combn(seq_len(nrow(nodes)),2L)
stopifnot(ncol(pairs)==6786L)
role <- nodes$main_role_cameo
main <- setdiff(roles,"GOV")
matching <- roles[table(factor(role,levels=roles))>=2L]
stopifnot(identical(setdiff(roles,matching),"OPP"))
Xall <- matrix(1,ncol(pairs),1,dimnames=list(NULL,"edges"))
for(code in matching) Xall <- cbind(Xall,as.numeric(role[pairs[1,]]==code & role[pairs[2,]]==code))
colnames(Xall)[-1] <- paste0("nodematch.main_role_cameo.",matching)
for(code in main) {
  col <- as.numeric(role[pairs[1,]]==code)+as.numeric(role[pairs[2,]]==code)
  Xall <- cbind(Xall,col)
  colnames(Xall)[ncol(Xall)] <- paste0("nodefactor.main_role_cameo.",code)
}
brandes <- function(a) {
  n<-nrow(a); ans<-numeric(n)
  adj<-lapply(seq_len(n),function(v)which(a[v,]>0))
  for(s in seq_len(n)) {
    pred<-vector("list",n); sigma<-numeric(n);sigma[s]<-1
    distance<-rep(-1L,n);distance[s]<-0L
    queue<-s; head<-1L; stack<-integer()
    while(head<=length(queue)) {
      v<-queue[head];head<-head+1L;stack<-c(stack,v)
      for(w in adj[[v]]) {
        if(distance[w]<0L){queue<-c(queue,w);distance[w]<-distance[v]+1L}
        if(distance[w]==distance[v]+1L){sigma[w]<-sigma[w]+sigma[v];pred[[w]]<-c(pred[[w]],v)}
      }
    }
    delta<-numeric(n)
    for(w in rev(stack)) {
      for(v in pred[[w]]) delta[v]<-delta[v]+sigma[v]/sigma[w]*(1+delta[w])
      if(w!=s)ans[w]<-ans[w]+delta[w]
    }
  }
  ans/2
}
rows<-list(); coefficient_rows<-list(); centrality_rows<-list()
for(scale in c("sentence","paragraph","report")) {
  raw<-read(file.path(public,"data",paste0("adjacency_",scale,".csv")))
  stopifnot(identical(raw[[1]],nodes$actor_id),identical(names(raw)[-1],nodes$actor_id))
  weighted<-as.matrix(raw[-1]);storage.mode(weighted)<-"double"
  stopifnot(all(weighted==t(weighted)),all(diag(weighted)==0),all(weighted>=0))
  a<-(weighted>0)*1; y<-a[cbind(pairs[1,],pairs[2,])]
  expected_c<-all_centrality[all_centrality$scale==scale,]
  expected_c<-expected_c[match(nodes$actor_id,expected_c$actor_id),]
  e<-eigen(a,symmetric=TRUE); v<-e$vectors[,1];if(sum(v)<0)v<--v;v<-v/max(v)
  errors<-c(degree=max(abs(rowSums(a)-expected_c$Degree)),betweenness=max(abs(brandes(a)-expected_c$Betweenness)),eigenvector=max(abs(v-expected_c$Eigenvector)))
  stopifnot(errors[1]==0,errors[2]<1e-7,errors[3]<1e-7)
  centrality_rows[[length(centrality_rows)+1]]<-data.frame(scale=scale,nodes=nrow(a),edges=sum(y),isolates=sum(rowSums(a)==0),degree_error=errors[1],betweenness_error=errors[2],eigenvector_error=errors[3])
  for(stage in 1:3) {
    keep<-if(stage==1)"edges" else if(stage==2)c("edges",paste0("nodefactor.main_role_cameo.",main)) else colnames(Xall)
    X<-Xall[,keep,drop=FALSE];free<-rep(TRUE,length(y)); boundary<-numeric()
    if(stage==3)for(code in matching) {
      term<-paste0("nodematch.main_role_cameo.",code);affected<-X[,term]==1
      if(all(y[affected]==0)){free[affected]<-FALSE;boundary[term]<--Inf}
      if(all(y[affected]==1)){free[affected]<-FALSE;boundary[term]<-Inf}
    }
    X<-X[free,setdiff(colnames(X),names(boundary)),drop=FALSE]; yy<-y[free]
    stopifnot(qr(X)$rank==ncol(X))
    fit<-glm.fit(X,yy,family=binomial(),control=glm.control(epsilon=1e-12,maxit=100))
    stopifnot(fit$converged,all(is.finite(fit$coefficients)))
    beta<-fit$coefficients
    se<-sqrt(diag(solve(crossprod(X,X*fit$weights))))
    ll<-sum(dbinom(yy,1,fit$fitted.values,log=TRUE))
    expected<-all_coefficients[all_coefficients$scale==scale & all_coefficients$model==stage,]
    finite<-expected[expected$parameter_status=="finite",]
    stopifnot(setequal(finite$term,names(beta)))
    ix<-match(names(beta),finite$term)
    beta_error<-max(abs(beta-finite$estimate[ix]));se_error<-max(abs(se-finite$std_error[ix]))
    # Compress identical covariate-and-response rows without using ergm.
    # This reproduces the original binomial GLM's default IRLS covariance;
    # the tighter uncompressed fit above independently verifies its optimum.
    group_key<-apply(cbind(X,response=yy),1,paste,collapse=",")
    group<-match(group_key,unique(group_key))
    weights<-tabulate(group); grouped_X<-X[match(seq_along(weights),group),,drop=FALSE]
    grouped_y<-yy[match(seq_along(weights),group)]
    grouped_fit<-glm.fit(grouped_X,grouped_y,weights=weights,family=binomial(),control=glm.control(maxit=10000))
    grouped_se<-sqrt(diag(solve(crossprod(grouped_X,grouped_X*grouped_fit$weights))))
    grouped_beta_error<-max(abs(grouped_fit$coefficients-finite$estimate[ix]))
    grouped_se_error<-max(abs(grouped_se-finite$std_error[ix]))
    bound<-expected[grepl("^boundary_",expected$parameter_status),]
    stopifnot(setequal(bound$term,names(boundary)))
    if(nrow(bound))stopifnot(all(sign(bound$estimate)==sign(boundary[bound$term])),all(is.infinite(bound$estimate)))
    criteria<-all_fits[all_fits$scale==scale & all_fits$model==stage,]
    stopifnot(nrow(criteria)==1L)
    ll_error<-abs(ll-criteria$logLik)
    aic<- -2*ll+2*length(beta);bic<- -2*ll+log(sum(free))*length(beta)
    aic_error<-abs(aic-criteria$AIC);bic_error<-abs(bic-criteria$BIC)
    pass<-beta_error<1e-5 && grouped_beta_error<1e-10 && grouped_se_error<1e-10 && ll_error<1e-7 && aic_error<1e-7 && bic_error<1e-7
    rows[[length(rows)+1]]<-data.frame(scale=scale,model=stage,finite_parameters=length(beta),boundary_parameters=length(boundary),free_dyads=sum(free),independent_logLik=ll,independent_AIC=aic,independent_BIC=bic,coefficient_max_error=beta_error,se_max_error=se_error,grouped_coefficient_error=grouped_beta_error,grouped_se_error=grouped_se_error,logLik_error=ll_error,AIC_error=aic_error,BIC_error=bic_error,PASS=pass)
    coefficient_rows[[length(coefficient_rows)+1]]<-data.frame(scale=scale,model=stage,term=names(beta),independent_estimate=unname(beta),expected_estimate=finite$estimate[ix],independent_se=unname(se),expected_se=finite$std_error[ix],compressed_estimate=unname(grouped_fit$coefficients),compressed_se=unname(grouped_se))
  }
}
result<-do.call(rbind,rows)
write.csv(result,file.path(qa,"independent_dyad_models.csv"),row.names=FALSE)
write.csv(do.call(rbind,coefficient_rows),file.path(qa,"independent_dyad_coefficients.csv"),row.names=FALSE)
write.csv(do.call(rbind,centrality_rows),file.path(qa,"independent_centralities.csv"),row.names=FALSE)

stopifnot(all(result$PASS))
new_run_checks<-list()
if(!is.null(results_arg)){
  src<-normalizePath(results_arg,winslash="/",mustWork=TRUE)
  if(dir.exists(file.path(src,"analysis")))src<-file.path(src,"analysis")
  manifest_path<-file.path(dirname(src),"run_manifest.json")
  stopifnot(file.exists(manifest_path))
  run_manifest<-read_json(manifest_path,simplifyVector=TRUE)
  stopifnot(identical(run_manifest$input_manifest_sha256,input_hash))
  result_table<-function(filename){
    aggregate<-file.path(src,filename)
    if(file.exists(aggregate))return(read(aggregate))
    # The collector runs after the full model; completed stages remain
    # independently verifiable while an isolated Model 4 is still running.
    paths<-unlist(lapply(c("sentence","paragraph","report"),function(scale)
      file.path(src,scale,paste0("model_",1:3),filename)))
    paths<-paths[file.exists(paths)]
    if(!length(paths))stop("No completed Models 1-3 table found: ",filename)
    do.call(rbind,lapply(paths,read))
  }
  nc<-result_table("coefficients.csv");nf<-result_table("model_fit.csv")
  nc<-nc[nc$model %in% 1:3,];nf<-nf[nf$model %in% 1:3,]
  stopifnot(nrow(nf)>0L,!anyDuplicated(paste(nf$scale,nf$model)))
  stopifnot(setequal(paste(nc$scale,nc$model),paste(nf$scale,nf$model)))
  computed<-do.call(rbind,coefficient_rows)
  for(i in seq_len(nrow(nf))){
    scale<-nf$scale[i];stage<-nf$model[i]
    z<-nc[nc$scale==scale & nc$model==stage,];ex<-all_coefficients[all_coefficients$scale==scale & all_coefficients$model==stage,]
    stopifnot(!anyDuplicated(z$term),setequal(z$term,ex$term))
    ex<-ex[match(z$term,ex$term),]
    stopifnot(identical(z$parameter_status,ex$parameter_status))
    finite<-z$parameter_status=="finite"
    b<-computed[computed$scale==scale & computed$model==stage,];b<-b[match(z$term[finite],b$term),]
    ce<-max(abs(z$estimate[finite]-b$compressed_estimate));se<-max(abs(z$std_error[finite]-b$compressed_se))
    pe<-max(abs(z$p_value[finite]-2*pnorm(-abs(b$compressed_estimate/b$compressed_se))))
    boundary<-grepl("^boundary_",z$parameter_status)
    if(any(boundary))stopifnot(all(is.infinite(z$estimate[boundary])),all(sign(z$estimate[boundary])==sign(ex$estimate[boundary])))
    stopifnot(all(is.na(z$std_error[!finite])),all(is.na(z$p_value[!finite])))
    check<-result[result$scale==scale & result$model==stage,]
    stopifnot(nrow(check)==1L,isTRUE(nf$numerical_criterion_met[i]))
    le<-abs(nf$logLik[i]-check$independent_logLik);ae<-abs(nf$AIC[i]-check$independent_AIC);be<-abs(nf$BIC[i]-check$independent_BIC)
    stopifnot(ce<1e-8,se<1e-8,pe<1e-8,le<1e-7,ae<1e-7,be<1e-7)
    new_run_checks[[length(new_run_checks)+1L]]<-list(scale=scale,model=stage,status="PASS",coefficient_max_error=ce,se_max_error=se,p_value_max_error=pe,logLik_error=le,AIC_error=ae,BIC_error=be)
  }
  if(file.exists(file.path(src,"centrality.csv"))){
    z<-read(file.path(src,"centrality.csv"));key<-paste(z$scale,z$actor_id)
    stopifnot(!anyDuplicated(key));ix<-match(key,paste(all_centrality$scale,all_centrality$actor_id));stopifnot(!anyNA(ix))
    for(field in c("Degree","Betweenness","Eigenvector"))stopifnot(max(abs(z[[field]]-all_centrality[[field]][ix]))<1e-7)
  }
}
list(status="PASS",scope="Independent frozen-input, centrality and Models 1-3 validation. Model 4 convergence, coefficients and structural GOF are not validated by this script.",
  checked_at=format(Sys.time(),"%Y-%m-%dT%H:%M:%S%z"),script_sha256=hash(script),input_manifest_sha256=input_hash,
  expected_manifest_sha256=hash(file.path(public,"expected","expected_manifest.json")),input_files_verified=length(input_manifest$files),expected_files_verified=length(expected_manifest$files),
  actor_scale_rows=351L,dyad_independent_models=9L,new_run_models=new_run_checks,
  max_errors=lapply(result[c("grouped_coefficient_error","grouped_se_error","logLik_error","AIC_error","BIC_error")],max),
  covariance_note="Default IRLS on response-separated compressed dyads reproduces stored covariance. A tighter uncompressed GLM separately checks the likelihood optimum; small final-iterate covariance differences are reported, not substituted for the archived results.",
  r_version=as.character(getRversion()),packages=list(jsonlite=as.character(packageVersion("jsonlite")),digest=as.character(packageVersion("digest"))),
  evidence=c("independent_dyad_models.csv","independent_dyad_coefficients.csv","independent_centralities.csv"))
}
receipt<-tryCatch(main(),error=function(e)list(status="FAIL",checked_at=format(Sys.time(),"%Y-%m-%dT%H:%M:%S%z"),error=conditionMessage(e),script_sha256=tryCatch(hash(script),error=function(e)NA_character_)))
write_json(receipt,receipt_path,pretty=TRUE,auto_unbox=TRUE,na="null",digits=16)
cat(toJSON(receipt[intersect(c("status","scope","error","dyad_independent_models","actor_scale_rows","new_run_models"),names(receipt))],auto_unbox=TRUE,na="null",pretty=TRUE),"\n")
quit(status=if(identical(receipt$status,"PASS"))0L else 1L)
