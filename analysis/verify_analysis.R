#!/usr/bin/env Rscript
# Verify actual saved RDS fits, all known boundaries, coefficients and GOF without refitting.
options(stringsAsFactors=FALSE,width=130)
script<-normalizePath(sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)),winslash="/")
source(file.path(dirname(script),"helper_paths.R"))
suppressPackageStartupMessages({library(network);library(ergm);library(jsonlite);library(digest)})
source(file.path(package_root,"analysis_paths.R"))
analysis_root<-file.path(run_root,"analysis")
hash<-function(path)digest::digest(file=path,algo="sha256")
freeze_path<-file.path(data_root,"input_manifest.json");freeze<-read_json(freeze_path,simplifyVector=FALSE)
stopifnot(as.integer(freeze$schema_version)==1L,freeze$reference=="GOV",as.integer(freeze$actors)==117L)
for(binding in freeze$files)stopifnot(identical(hash(file.path(data_root,binding$path)),binding$sha256))
node_path<-file.path(data_root,"nodes.csv");nodes<-read.csv(node_path,check.names=FALSE,fileEncoding="UTF-8-BOM")
audit<-read.csv(file.path(data_root,"main_role_cameo.csv"),check.names=FALSE,fileEncoding="UTF-8-BOM")
stopifnot(nrow(nodes)==117L,!anyDuplicated(nodes$actor_id),!any(nodes$main_role_cameo=="Multiple"),
  setequal(nodes$actor_id,audit$actor_id),identical(nodes$main_role_cameo,audit$main_role_cameo[match(nodes$actor_id,audit$actor_id)]))
checks<-list();requested<-sub("^--scales=","",grep("^--scales=",commandArgs(TRUE),value=TRUE))
scales<-if(length(requested))strsplit(requested,",",fixed=TRUE)[[1L]] else c("paragraph","sentence","report")
stopifnot(all(scales %in% c("paragraph","sentence","report")))
requested_stages<-sub("^--stages=","",grep("^--stages=",commandArgs(TRUE),value=TRUE))
stages<-if(length(requested_stages))as.integer(strsplit(requested_stages,",",fixed=TRUE)[[1L]]) else 1:4
stopifnot(length(stages)>0L,!anyNA(stages),all(stages %in% 1:4),!anyDuplicated(stages))
terminal_without_fit<-c("NUMERICAL_FAILURE","STOPPED_RESOURCE_LIMIT","INTERRUPTED","SUPERSEDED_AUTHOR_POLICY_CHANGE","STOPPED_UNHANDLED_UPPER_BOUNDARY","INVALID_UNHANDLED_UPPER_BOUNDARY","NOT_RUN_PREDECESSOR_UNAVAILABLE","NONIDENTIFIABLE_SPECIFICATION","UNEXPECTED_TERM_SET")
canonical<-function(x)sub("^offset\\((.*)\\)$","\\1",x)
for(scale in scales) {
  matrix_path<-file.path(data_root,paste0("adjacency_",scale,".csv"));d<-read.csv(matrix_path,check.names=FALSE,fileEncoding="UTF-8-BOM")
  a<-as.matrix(d[-1L]);rownames(a)<-d[[1L]];a<-(a>0)*1L
  ordered<-nodes[match(rownames(a),nodes$actor_id),];roles<-sort(unique(ordered$main_role_cameo))
  sizes<-table(factor(ordered$main_role_cameo,levels=roles));matching<-roles[as.integer(sizes)>=2L];singleton<-setdiff(roles,matching)
  main<-setdiff(roles,"GOV");deg<-rowSums(a);u<-upper.tri(a);shared<-a%*%a
  independent_stats<-c(edges=sum(a[u]))
  for(code in matching)independent_stats[paste0("nodematch.main_role_cameo.",code)]<-sum(a[u&(outer(ordered$main_role_cameo==code,ordered$main_role_cameo==code,"&"))])
  for(code in main)independent_stats[paste0("nodefactor.main_role_cameo.",code)]<-sum(deg[ordered$main_role_cameo==code])
  independent_stats["gwesp.fixed.0.3"]<-sum(exp(.3)*(1-(1-exp(-.3))^shared[u&a>0]))
  pairs<-which(u,arr.ind=TRUE);r<-ordered$main_role_cameo
  design<-matrix(1,nrow(pairs),1,dimnames=list(NULL,"edges"))
  for(code in matching)design<-cbind(design,setNames(data.frame(as.integer(r[pairs[,1L]]==code&r[pairs[,2L]]==code)),paste0("nodematch.main_role_cameo.",code)))
  for(code in main)design<-cbind(design,setNames(data.frame(as.integer(r[pairs[,1L]]==code)+as.integer(r[pairs[,2L]]==code)),paste0("nodefactor.main_role_cameo.",code)))
  design<-as.matrix(design);upper_bounds<-colSums(design)
  for(stage in stages) {
    folder<-resolve_model_folder(analysis_root,scale,stage);receipt_path<-file.path(folder,"fit_status.json")
    stopifnot(file.exists(receipt_path))
    status<-read_json(receipt_path,simplifyVector=TRUE)
    stopifnot(status$model==stage,status$scale==scale,status$status!="RUNNING",identical(status$input_hashes$nodes,hash(node_path)),
      identical(status$input_hashes$adjacency,hash(matrix_path)),identical(status$input_hashes$role_freeze_manifest,hash(freeze_path)),
      identical(status$input_hashes$main_role_cameo,hash(file.path(data_root,"main_role_cameo.csv"))))
    if(!is.null(status$source_path))stopifnot(identical(hash(file.path(run_root,status$source_path)),status$source_sha256))
    expected_terms<-c("edges",if(stage>=3L)paste0("nodematch.main_role_cameo.",matching),if(stage>=2L)paste0("nodefactor.main_role_cameo.",main),if(stage==4L)"gwesp.fixed.0.3")
    if(!file.exists(file.path(folder,"model.rds"))) {
      stopifnot(status$status %in% terminal_without_fit,!isTRUE(status$numerical_criterion_met),!is.null(status$error))
      if(status$status=="NONIDENTIFIABLE_SPECIFICATION")stopifnot(!status$preflight$unrestricted$full_rank||!status$preflight$restricted$full_rank)
      if(status$status=="STOPPED_RESOURCE_LIMIT")stopifnot(status$wallclock_limit_minutes>0,status$elapsed_seconds>=status$wallclock_limit_minutes*60)
      checks[[paste(scale,stage,sep="_")]]<-list(status="TERMINAL_STATUS_VERIFIED",fit_status=status$status,no_accepted_inference=TRUE,error=status$error,
        requested_terms=expected_terms,omitted_singleton_matching=if(stage>=3L)singleton else character(),fit_status_sha256=hash(receipt_path))
      next
    }
    model_path<-file.path(folder,"model.rds");fit<-readRDS(model_path);net<-fit$network
    stopifnot(identical(hash(model_path),status$model_sha256),identical(hash(file.path(folder,"coefficients.csv")),status$coefficients_sha256),
      identical(as.character(get.vertex.attribute(net,"vertex.names")),ordered$actor_id),identical(as.character(get.vertex.attribute(net,"main_role_cameo")),ordered$main_role_cameo),
      isTRUE(all.equal(unname(as.matrix(net,matrix.type="adjacency")),unname(a),check.attributes=FALSE)))
    cf<-coef(fit);scientific_names<-canonical(names(cf));stopifnot(identical(scientific_names,expected_terms))
    relevant_bounds<-intersect(expected_terms,names(upper_bounds))
    lower<-relevant_bounds[independent_stats[relevant_bounds]==0]
    upper<-relevant_bounds[independent_stats[relevant_bounds]==upper_bounds[relevant_bounds]]
    required_boundary<-c(setNames(rep(-1,length(lower)),lower),setNames(rep(1,length(upper)),upper))
    canonical_cf<-setNames(cf,scientific_names)
    if(length(required_boundary))stopifnot(all(is.infinite(canonical_cf[names(required_boundary)])),
      all(sign(canonical_cf[names(required_boundary)])==required_boundary),all(fit$offset[match(names(required_boundary),scientific_names)]))
    stopifnot(setequal(scientific_names[is.infinite(cf)],names(required_boundary)),
      !any(grepl("MPLE does not exist|MLE is poorly defined",status$warnings,ignore.case=TRUE)),nobs(fit)==sum(u),attr(logLik(fit),"df")==sum(is.finite(cf)))
    stopifnot(abs(BIC(fit)-(log(attr(logLik(fit),"nobs"))*attr(logLik(fit),"df")-2*as.numeric(logLik(fit))))<1e-8)
    out<-read.csv(file.path(folder,"coefficients.csv"),check.names=FALSE);ix<-match(scientific_names,out$term)
    stopifnot(!anyNA(ix),!anyDuplicated(out$term),all(is.infinite(out$estimate[ix])==is.infinite(cf)),
      all(sign(out$estimate[ix][is.infinite(cf)])==sign(cf[is.infinite(cf)])),
      isTRUE(all.equal(out$estimate[ix][is.finite(cf)],unname(cf[is.finite(cf)]),tolerance=1e-12)))
    omitted<-if(stage>=3L)paste0("nodematch.main_role_cameo.",singleton) else character()
    stopifnot(setequal(setdiff(out$term,scientific_names),omitted))
    if(length(omitted)) {
      z<-out[match(omitted,out$term),]
      stopifnot(all(z$parameter_status=="unidentifiable_singleton_omitted"),all(is.na(z$estimate)),all(is.na(z$std_error)),all(is.na(z$p_value)))
    }
    observed<-independent_stats[expected_terms]
    stopifnot(isTRUE(all.equal(unname(fit$nw.stats),unname(observed),tolerance=1e-10,check.attributes=FALSE)))
    package_stats<-summary(fit$formula)
    stopifnot(isTRUE(all.equal(unname(package_stats),unname(observed),tolerance=1e-10,check.attributes=FALSE)))
    unavailable<-!is.finite(cf)
    if(length(fit$estimable)==length(cf))unavailable<-unavailable|!fit$estimable
    stopifnot(all(is.na(out$std_error[ix][unavailable])),all(is.na(out$p_value[ix][unavailable])))
    if(isTRUE(status$numerical_criterion_met)) {
      sm<-summary(fit)$coefficients;j<-match(names(cf),rownames(sm));ok<-!unavailable
      stopifnot(isTRUE(all.equal(out$std_error[ix][ok],unname(sm[j,2L][ok]),tolerance=1e-12)),
        isTRUE(all.equal(out$p_value[ix][ok],unname(sm[j,ncol(sm)][ok]),tolerance=1e-12)))
    } else stopifnot(all(is.na(out$std_error)),all(is.na(out$p_value)))
    direct_likelihood<-NULL
    if(stage<=3L&&isTRUE(status$numerical_criterion_met)) {
      dx<-design[,expected_terms,drop=FALSE];fixed<-rep(NA_integer_,nrow(dx))
      for(term in names(required_boundary))fixed[dx[,term]>0]<-if(required_boundary[term]>0)1L else 0L
      free<-is.na(fixed);stopifnot(all(a[u][!free]==fixed[!free]))
      finite<-is.finite(cf);eta<-as.numeric(dx[free,finite,drop=FALSE]%*%cf[finite])
      direct_ll<-sum(dbinom(a[u][free],size=1L,prob=plogis(eta),log=TRUE))
      stopifnot(abs(direct_ll-as.numeric(logLik(fit)))<1e-8)
      direct_likelihood<-list(bernoulli_loglik=direct_ll,package_loglik=as.numeric(logLik(fit)),absolute_difference=abs(direct_ll-as.numeric(logLik(fit))),
        free_dyads=sum(free),fixed_present=sum(fixed==1L,na.rm=TRUE),fixed_absent=sum(fixed==0L,na.rm=TRUE),finite_df=attr(logLik(fit),"df"),package_nobs=nobs(fit),
        logLik_nobs=attr(logLik(fit),"nobs"),BIC_nobs=attr(logLik(fit),"nobs"))
    }
    gof_check<-NULL
    if(stage==4L&&isTRUE(status$numerical_criterion_met)) {
      stopifnot(any(grepl("Converged with 99% confidence.",status$stopping_evidence,fixed=TRUE)),!isTRUE(fit$failure),status$iterations<=60L)
      gof<-readRDS(file.path(folder,"gof.rds"));gs<-read_json(file.path(folder,"gof_status.json"),simplifyVector=TRUE)
      stopifnot(gs$status=="COMPLETE",gs$simulations==1000L,identical(gs$cache_key,status$cache_key),
        all(vapply(c("deg","espart","triadcensus","model"),function(z)nrow(gof[[paste0("sim.",z)]])==1000L,logical(1))),
        isTRUE(all.equal(unname(gof$obs.model),unname(observed),tolerance=1e-10,check.attributes=FALSE)))
      bj<-match(names(required_boundary),canonical(colnames(gof$sim.model)))
      stopifnot(!anyNA(bj),all(sweep(gof$sim.model[,bj,drop=FALSE],2L,independent_stats[names(required_boundary)],"-")==0))
      gof_check<-list(simulations=1000L,observed_sufficient_statistics_match=TRUE,all_simulations_on_exact_boundary_face=TRUE,gof_sha256=hash(file.path(folder,"gof.rds")))
    }
    checks[[paste(scale,stage,sep="_")]]<-list(status="SAVED_MODEL_VERIFIED",fit_status=status$status,network_and_native_roles_match=TRUE,formula_terms_match=TRUE,
      coefficients_and_inference_exports_match=TRUE,independently_reconstructed_sufficient_statistics_match=TRUE,singleton_matching_omissions_correct=TRUE,
      all_independently_known_boundaries_have_correct_signed_infinity=TRUE,boundary_inference_absent=TRUE,
      direct_likelihood=direct_likelihood,fit_status_sha256=hash(receipt_path),model_sha256=hash(model_path),gof=gof_check)
  }
}
receipt<-if(length(scales)==3L)"saved_model_verification.json" else paste0("saved_model_verification_",paste(scales,collapse="_"),".json")
if(!identical(stages,1:4))receipt<-sub("[.]json$",paste0("_stages_",paste(stages,collapse="_"),".json"),receipt)
closeout_path<-file.path(analysis_root,"policy_closeout.json")
closeout<-if(file.exists(closeout_path))read_json(closeout_path,simplifyVector=TRUE) else NULL
write_json(list(status="PASS",evidence_status=if(!is.null(closeout)&&identical(closeout$role_freeze_sha256,hash(freeze_path)))closeout$status else "ACTIVE_FROZEN_POLICY",
  role_source="Hash-bound human-approved public input table",
  public_input_manifest_sha256=hash(freeze_path),checked_statuses=length(checks),
  verified_saved_models=sum(vapply(checks,function(x)x$status=="SAVED_MODEL_VERIFIED",logical(1))),checks=checks),file.path(analysis_root,receipt),pretty=TRUE,auto_unbox=TRUE,digits=15)
cat("Verified ",length(checks)," terminal model statuses without refitting.\n",sep="")
