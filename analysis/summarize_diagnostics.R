#!/usr/bin/env Rscript
options(stringsAsFactors=FALSE,width=130)
script<-normalizePath(sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)),winslash="/")
source(file.path(dirname(script),"helper_paths.R"))
suppressPackageStartupMessages({library(ergm);library(jsonlite);library(coda);library(digest)})
source(file.path(package_root,"analysis_paths.R"))
root<-file.path(run_root,"analysis")
freeze_path<-file.path(data_root,"input_manifest.json")
freeze<-read_json(freeze_path,simplifyVector=FALSE)
stopifnot(as.integer(freeze$schema_version)==1L,freeze$reference=="GOV")
freeze_hash<-digest::digest(file=freeze_path,algo="sha256")
all_rows<-list();summaries<-list()
for(scale in c("sentence","paragraph","report")) {
  folder<-resolve_model_folder(root,scale,4L)
  fit_status<-if(file.exists(file.path(folder,"fit_status.json")))read_json(file.path(folder,"fit_status.json"),simplifyVector=TRUE) else NULL
  if(!is.null(fit_status))stopifnot(identical(fit_status$input_hashes$role_freeze_manifest,freeze_hash))
  if(!file.exists(file.path(folder,"gof.rds"))) {
    if(!is.null(fit_status)) {
      pending_gof<-if(file.exists(file.path(folder,"gof_status.json")))read_json(file.path(folder,"gof_status.json"),simplifyVector=TRUE)$status else "NOT_AVAILABLE"
      accepted<-isTRUE(fit_status$numerical_criterion_met)
      summaries[[scale]]<-list(scale=scale,capacity_policy="all_recorded_capacities",role_freeze_sha256=freeze_hash,
        numerical_convergence_status=fit_status$status,numerical_criterion_met=accepted,
        computational_gof_status=if(accepted)pending_gof else "NOT_RUN_NO_ACCEPTED_FULL_MODEL",structural_fit_status="NOT_ASSESSED",simulations=0L,
        reason=fit_status$error,interpretation=if(accepted)"Numerical fit accepted; structural goodness of fit is not yet available." else "No accepted full-model coefficients or structural goodness-of-fit conclusion is available.")
      write_json(summaries[[scale]],file.path(folder,"diagnostic_summary.json"),pretty=TRUE,auto_unbox=TRUE,na="null",digits=12)
    }
    next
  }
  g<-readRDS(file.path(folder,"gof.rds"))
  gs<-read_json(file.path(folder,"gof_status.json"),simplifyVector=TRUE)
  stopifnot(isTRUE(fit_status$numerical_criterion_met),identical(gs$status,"COMPLETE"),identical(gs$cache_key,fit_status$cache_key))
  rows<-list()
  for(component in c("deg","espart","triadcensus","model")) {
    obs<-g[[paste0("obs.",component)]];sim<-g[[paste0("sim.",component)]]
    stopifnot(nrow(sim)==1000L,length(obs)==ncol(sim))
    qlo<-apply(sim,2,quantile,probs=.025);qhi<-apply(sim,2,quantile,probs=.975)
    lo<-apply(sim,2,min);hi<-apply(sim,2,max)
    rows[[component]]<-data.frame(scale=scale,statistic=component,bin=if(component=="model")sub("^offset\\((.*)\\)$","\\1",names(obs)) else names(obs),observed=as.numeric(obs),simulated_mean=colMeans(sim),
      simulated_min=lo,simulated_max=hi,simulated_q025=qlo,simulated_q975=qhi,
      outside_pointwise_95=obs<qlo|obs>qhi,outside_simulated_range=obs<lo|obs>hi)
  }
  result<-do.call(rbind,rows);rownames(result)<-NULL
  write.csv(result,file.path(folder,"gof_comparison.csv"),row.names=FALSE,na="")
  all_rows[[scale]]<-result
  fit<-readRDS(file.path(folder,"model.rds"));cf<-coef(fit);finite<-is.finite(cf)
  ess<-coda::effectiveSize(fit$sample);ess<-ess[intersect(names(ess),names(cf)[finite])]
  ad<-coda::autocorr.diag(fit$sample,lags=1);ac<-as.numeric(ad[,intersect(colnames(ad),names(cf)[finite]),drop=FALSE])
  isolates<-rows$deg[rows$deg$bin=="0",]
  gof_status<-read_json(file.path(folder,"gof_status.json"),simplifyVector=TRUE)
  summaries[[scale]]<-list(scale=scale,capacity_policy="all_recorded_capacities",role_freeze_sha256=freeze_hash,simulations=1000L,
    numerical_convergence_status=fit_status$status,numerical_criterion_met=isTRUE(fit_status$numerical_criterion_met),
    numerical_stopping_evidence=fit_status$stopping_evidence,computational_gof_status=gof_status$status,
    structural_fit_status=if(any(result$outside_pointwise_95))"POINTWISE_DISCREPANCIES_REQUIRING_QUALIFICATION" else "NO_POINTWISE_DISCREPANCIES_OBSERVED_NOT_VALIDATION",
    finite_parameter_ess_min=min(ess),finite_parameter_ess_max=max(ess),
    lag1_autocorrelation_max=max(ac,na.rm=TRUE),boundary_parameters=sub("^offset\\((.*)\\)$","\\1",names(cf)[is.infinite(cf)]),unidentifiable_singleton_matching=fit_status$omitted_singleton_matching,observed_isolates=isolates$observed,
    simulated_isolates_mean=isolates$simulated_mean,simulated_isolates_min=isolates$simulated_min,simulated_isolates_max=isolates$simulated_max,
    outside_pointwise_95_count=sum(result$outside_pointwise_95),
    outside_pointwise_95_bins=result[result$outside_pointwise_95,c("statistic","bin","observed","simulated_q025","simulated_q975")],
    outside_full_simulation_range_count=sum(result$outside_simulated_range),
    outside_full_simulation_range_bins=result[result$outside_simulated_range,c("statistic","bin","observed","simulated_min","simulated_max")],
    pointwise_notice="Pointwise simulation envelopes are descriptive diagnostics, not multiplicity-adjusted omnibus hypothesis tests.",
    numerical_notice="The stopping criterion, MCMC dependence and structural goodness of fit are assessed separately.")
  write_json(summaries[[scale]],file.path(folder,"diagnostic_summary.json"),pretty=TRUE,auto_unbox=TRUE,na="null",digits=12)
  cat(scale,": GOF1000; finite ESS ",round(min(ess),1),"-",round(max(ess),1),"; lag1max ",round(max(ac,na.rm=TRUE),3),"; out-of-range bins ",sum(result$outside_simulated_range),"\n",sep="")
}
if(length(all_rows))write.csv(do.call(rbind,all_rows),file.path(root,"gof_comparison.csv"),row.names=FALSE,na="")
write_json(summaries,file.path(root,"diagnostic_summary.json"),pretty=TRUE,auto_unbox=TRUE,na="null",digits=12)
