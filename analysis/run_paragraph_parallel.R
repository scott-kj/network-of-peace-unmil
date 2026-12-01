#!/usr/bin/env Rscript
# Isolated paragraph-only PSOCK execution derived from frozen run_analysis.R.
# Scientific formulas, initializer and original nonparallel control arguments are retained.
# The worker count/streams change the stochastic trajectory, not the target model.
options(stringsAsFactors=FALSE,width=130)
raw_args<-commandArgs(TRUE)
value_arg<-function(name,default=NULL) {
  key<-paste0("--",name);eq<-grep(paste0("^",key,"="),raw_args,value=TRUE)
  pos<-which(raw_args==key)
  if(length(eq)+length(pos)>1L)stop("Repeated option: ",key)
  if(length(eq))return(sub(paste0("^",key,"="),"",eq))
  if(length(pos)){if(pos==length(raw_args)||startsWith(raw_args[pos+1L],"--"))stop("Missing value: ",key);return(raw_args[pos+1L])}
  default
}
if("--help" %in% raw_args){cat("Usage: Rscript --vanilla analysis/run_paragraph_parallel.R [--prepare|--collect|--boundary-stage3-proof|--cluster-check-only] [--scale paragraph] [--workers 4] [--run-id NAME] [--output DIRECTORY] [--time-limit-minutes 45] [--checkpoint]\nA run is isolated in OUTPUT/RUN-ID. Default OUTPUT is analysis/runs. Existing successful or terminal fits are reused; choose a new run-id for a new attempt. No dependencies are installed.\n");quit(status=0L)}
invoked_script<-normalizePath(sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)),winslash="/",mustWork=TRUE)
package_root<-dirname(invoked_script)
selected<-value_arg("scale","paragraph")
if(!identical(selected,"paragraph"))stop("This isolated runner permits only --scale paragraph.")
worker_text<-value_arg("workers","4")
if(!grepl("^[0-9]+$",worker_text))stop("workers must be an integer.")
workers<-as.integer(worker_text)
if(is.na(workers)||workers<2L||workers>64L)stop("workers must be between 2 and 64; this authorised run defaults to 4.")
run_id<-value_arg("run-id","p4par_20261201")
if(!grepl("^[a-zA-Z0-9_-]+$",run_id))stop("run-id must contain only letters, numbers, underscores or hyphens.")
output_parent<-value_arg("output",file.path(package_root,"runs"))
dir.create(output_parent,recursive=TRUE,showWarnings=FALSE)
output_parent<-normalizePath(output_parent,winslash="/",mustWork=TRUE)
output_root<-file.path(output_parent,run_id)
input_root<-file.path(package_root,"data")
analysis_root<-file.path(output_root,"analysis")
time_limit_minutes<-as.numeric(value_arg("time-limit-minutes","45"))
if(length(time_limit_minutes)!=1L||!is.finite(time_limit_minutes)||time_limit_minutes<=0)stop("time-limit-minutes must be positive.")
scales<-"paragraph"
args<-raw_args
prepare_only<-"--prepare" %in% args
collect_only<-"--collect" %in% args
boundary_proof_only<-"--boundary-stage3-proof" %in% args
reuse_only<-"--reuse-only" %in% args
checkpoint_enabled<-"--checkpoint" %in% args
cluster_check_only<-"--cluster-check-only" %in% args
if(sum(c(prepare_only,collect_only,boundary_proof_only,cluster_check_only))>1L)stop("Choose only one execution mode.")
# Parse a private immutable source snapshot completely before executing it.
script<-getOption("network_of_peace.frozen_source")
if(is.null(script)) {
  snapshot_dir<-file.path(output_root,"execution_snapshots");dir.create(snapshot_dir,recursive=TRUE,showWarnings=FALSE)
  snapshot<-file.path(snapshot_dir,paste0("paragraph_parallel_",format(Sys.time(),"%Y%m%dT%H%M%S"),"_",Sys.getpid(),".R"))
  if(!file.copy(invoked_script,snapshot,overwrite=FALSE))stop("Could not freeze source.")
  options(network_of_peace.frozen_source=normalizePath(snapshot,winslash="/",mustWork=TRUE))
  eval(parse(file=snapshot,keep.source=TRUE),envir=.GlobalEnv)
  quit(save="no",status=0L)
}
source_relative_path<-paste0("execution_snapshots/",basename(script))
extra_library<-Sys.getenv("NETWORK_OF_PEACE_R_LIBRARY","")
if(nzchar(extra_library)).libPaths(c(extra_library,.libPaths()))
if(.Platform$OS.type=="windows"&&!isTRUE(l10n_info()[["UTF-8"]]))invisible(Sys.setlocale("LC_ALL","English_United States.utf8"))
stopifnot(isTRUE(l10n_info()[["UTF-8"]]))
stopifnot(as.character(getRversion())=="4.6.1")
suppressPackageStartupMessages({library(igraph);library(network);library(ergm);library(jsonlite);library(digest);library(coda);library(Rglpk);library(slam)})
required_versions<-c(igraph="2.3.3",network="1.20.0",ergm="4.12.0",jsonlite="2.0.0",digest="0.6.39",coda="0.19-4.1",Rglpk="0.6-5.1",slam="0.1-56")
actual_versions<-vapply(names(required_versions),function(p)as.character(packageVersion(p)),character(1))
required_normalized<-vapply(required_versions,function(v)as.character(package_version(v)),character(1))
if(any(actual_versions!=required_normalized))stop("Package versions differ from the recorded analysis environment: ",paste(names(required_versions)[actual_versions!=required_normalized],collapse=", "))
hash<-function(path)digest::digest(file=path,algo="sha256")
write_csv<-function(x,path)utils::write.csv(x,path,row.names=FALSE,na="",fileEncoding="UTF-8")
write_json<-function(x,path)jsonlite::write_json(x,path,pretty=TRUE,auto_unbox=TRUE,na="null",null="null",digits=15)
stamp<-function()format(Sys.time(),"%Y-%m-%dT%H:%M:%S%z")
baseline_sha256<-"a0307419b4e6671337ff4cf74de14161be629677fe14fe5ce3b0cc227d3b5071"
stopifnot(identical(hash(file.path(package_root,"run_analysis.R")),baseline_sha256))
parallel_recipe<-list(workers=workers,type="PSOCK",version_check=TRUE,inherit_term_multithreading=FALSE,
  worker_rng="L'Ecuyer-CMRG",worker_seed=123L,parent_seed=123L,
  stream_initialization="parallel::clusterSetRNGStream(cluster, iseed=123L) before each fit/GOF phase",
  sampling="ergm divides the requested total sample size across workers using ceiling(total/workers); it does not multiply the requested total. Adaptive ESS is evaluated across chains.",
  original_control_semantics="Generic MCMC.samplesize=4096 and MCMC.effectiveSize=512 are retained exactly. Unchanged MCMLE-specific defaults may override them; resolved fields are recorded.",
  reproducibility="Reproducible for the recorded parallel configuration; not bit-identical to serial sampling.")

# Keep numeric parallel controls in saved objects. The native ergm-owned cluster
# is opened explicitly so paths, streams and process IDs can be audited, and is
# stopped by this wrapper on normal return, R error, or delivered interrupt.
with_paragraph_cluster<-function(control,phase,folder,code) {
  stopifnot(identical(control$parallel,workers),identical(control$parallel.type,"PSOCK"))
  if(!is.null(ergm:::ergm.cluster.started()))stop("Refusing to take ownership of a pre-existing cluster.")
  path<-file.path(folder,paste0("parallel_",phase,".json"))
  meta<-list(phase=phase,status="STARTING",parent_pid=Sys.getpid(),started_at=stamp(),
    source_sha256=hash(script),input_manifest_sha256=role_freeze$sha256,recipe=parallel_recipe,
    cleanup_scope="Only this invocation's ergm-owned PSOCK workers; external watchdog required if native worker I/O is not interruptible.")
  write_json(meta,path)
  on.exit({
    setTimeLimit(cpu=Inf,elapsed=Inf,transient=FALSE)
    cleanup_error<-tryCatch({ergm::ergm.stopCluster();NULL},error=function(e)conditionMessage(e))
    meta$cleanup_error<-cleanup_error
    meta$cluster_registry_cleared<-is.null(ergm:::ergm.cluster.started())
    meta$finished_at<-stamp()
    if(identical(meta$status,"RUNNING")||identical(meta$status,"STARTING"))meta$status<-"EXITED_DURING_ERROR_OR_INTERRUPT"
    write_json(meta,path)
  },add=TRUE)
  set.seed(123L)
  cl<-ergm::ergm.getCluster(control,stop_on_exit=NULL)
  stopifnot(length(cl)==workers)
  meta$worker_pids<-unlist(parallel::clusterCall(cl,Sys.getpid));write_json(meta,path)
  # Native ergm loads its worker packages using the master's lib.loc already;
  # set the full search paths explicitly for all subsequent worker dependencies.
  parallel::clusterCall(cl,function(paths){.libPaths(paths);NULL},.libPaths())
  parallel::clusterSetRNGStream(cl,iseed=123L)
  meta$parent_rng_kind<-as.list(RNGkind())
  meta$worker_details<-parallel::clusterCall(cl,function(packages){
    list(pid=Sys.getpid(),r_version=as.character(getRversion()),library_paths=as.list(.libPaths()),
      versions=as.list(vapply(packages,function(p)as.character(packageVersion(p)),character(1))),
      rng_kind=as.list(RNGkind()),rng_state_sha256=digest::digest(get(".Random.seed",envir=.GlobalEnv),algo="sha256"),
      term_multithreading=tryCatch(ergm::get.MT_terms(),error=function(e)NA_integer_))
  },names(required_versions))
  for(z in meta$worker_details) {
    stopifnot(identical(z$r_version,as.character(getRversion())),identical(unlist(z$versions),actual_versions),
      identical(z$rng_kind[[1L]],"L'Ecuyer-CMRG"),is.na(z$term_multithreading)||identical(z$term_multithreading,0L))
  }
  stopifnot(length(unique(vapply(meta$worker_details,`[[`,character(1),"rng_state_sha256")))==workers)
  meta$status<-"RUNNING";write_json(meta,path)
  value<-force(code)
  meta$status<-"COMPLETE"
  value
}
validate_role_freeze<-function(){
  path<-file.path(input_root,"input_manifest.json")
  if(!file.exists(path))stop("Missing public data/input_manifest.json.")
  m<-jsonlite::read_json(path,simplifyVector=FALSE)
  stopifnot(identical(as.integer(m$schema_version),1L),identical(as.integer(m$actors),117L),identical(m$reference,"GOV"))
  input_base<-paste0(normalizePath(input_root,winslash="/",mustWork=TRUE),"/")
  for(z in m$files){
    stopifnot(is.character(z$path),length(z$path)==1L,is.character(z$sha256),nchar(z$sha256)==64L)
    target<-normalizePath(file.path(input_root,z$path),winslash="/",mustWork=TRUE)
    if(!startsWith(tolower(target),tolower(input_base)))stop("Manifest path escapes data/: ",z$path)
    if(!identical(tolower(hash(target)),tolower(z$sha256)))stop("Input hash mismatch: ",z$path)
  }
  required<-c("nodes.csv","main_role_cameo.csv",paste0("adjacency_",c("sentence","paragraph","report"),".csv"))
  if(!all(required %in% vapply(m$files,`[[`,character(1),"path")))stop("Manifest lacks required analysis inputs.")
  m$actor_ids<-read.csv(file.path(input_root,"nodes.csv"),check.names=FALSE,fileEncoding="UTF-8-BOM")$actor_id
  stopifnot(length(m$actor_ids)==117L,!anyDuplicated(m$actor_ids))
  list(manifest=m,files=list(main_role_cameo=list(path=file.path(input_root,"main_role_cameo.csv"),sha256=hash(file.path(input_root,"main_role_cameo.csv")))),sha256=hash(path),wallclock_minutes=time_limit_minutes)
}
role_freeze<-validate_role_freeze();reference_role<-"GOV"
stopifnot(identical(role_freeze$sha256,"6dc5854cbfacc0df28c2820cd365004b5c716157226707500101b244c3498fec"))
retry_recipe<-NULL;retry_recipe_path<-character();attempt_id<-character();retry_failed<-FALSE
policy_closeout_path<-file.path(analysis_root,"policy_closeout.json")
dir.create(analysis_root,recursive=TRUE,showWarnings=FALSE)
run_manifest<-file.path(output_root,"run_manifest.json")
if(file.exists(run_manifest)){
  old<-read_json(run_manifest,simplifyVector=TRUE)
  stopifnot(identical(old$input_manifest_sha256,role_freeze$sha256),identical(as.numeric(old$time_limit_minutes),time_limit_minutes),
    identical(old$source_sha256,hash(script)),identical(as.integer(old$parallel$workers),workers),identical(old$scale,"paragraph"))
}else write_json(list(schema_version=1L,run_id=run_id,input_manifest_sha256=role_freeze$sha256,time_limit_minutes=time_limit_minutes,
  source_sha256=hash(script),source_path=source_relative_path,baseline_source_sha256=baseline_sha256,scale="paragraph",parallel=parallel_recipe,
  r_version=as.character(getRversion()),checkpoint_enabled=checkpoint_enabled,package_versions=as.list(actual_versions),created_at=stamp(),
  interpretation="New execution; never overwrites released expected results or manuscript. Wall-clock budget applies to full-model fitting; post-fit GOF is separately logged."),run_manifest)

if(cluster_check_only) {
  probe_control<-ergm::control.ergm(seed=123L,parallel=workers,parallel.type="PSOCK",
    parallel.version.check=TRUE,parallel.inherit.MT=FALSE)
  with_paragraph_cluster(probe_control,"startup_probe",analysis_root,TRUE)
  message("PSOCK startup probe passed; all owned workers stopped. No model estimation performed.")
  quit(save="no",status=0L)
}

selected_model_folder<-function(scale,stage) {
  base<-file.path(analysis_root,scale)
  pointer<-file.path(base,"model_4_selection.json")
  if(stage!=4L||!file.exists(pointer))return(file.path(base,paste0("model_",stage)))
  choice<-read_json(pointer,simplifyVector=TRUE)
  relative<-choice$relative_directory
  if(length(relative)!=1L||!grepl("^(model_4|attempts/[a-zA-Z0-9_-]+/model_4)$",relative))stop("Invalid selected-attempt directory.")
  selected_path<-file.path(base,relative)
  receipt<-file.path(selected_path,"fit_status.json")
  if(!file.exists(receipt)||!identical(hash(receipt),choice$fit_status_sha256))stop("Selected-attempt status hash mismatch.")
  selected_status<-read_json(receipt,simplifyVector=TRUE)
  stopifnot(identical(choice$cache_key,selected_status$cache_key),identical(choice$fit_status,selected_status$status))
  selected_path
}
select_full_attempt<-function(scale,folder,status) {
  if(identical(status$status,"RUNNING"))return(invisible(NULL))
  relative<-if(length(attempt_id))paste0("attempts/",attempt_id,"/model_4") else {
    base<-normalizePath(file.path(analysis_root,scale),winslash="/",mustWork=TRUE)
    substring(normalizePath(folder,winslash="/",mustWork=TRUE),nchar(base)+2L)
  }
  stopifnot(grepl("^(model_4|attempts/[a-zA-Z0-9_-]+/model_4)$",relative))
  pointer_path<-file.path(analysis_root,scale,"model_4_selection.json")
  receipt_hash<-hash(file.path(folder,"fit_status.json"))
  if(file.exists(pointer_path)) {
    old<-read_json(pointer_path,simplifyVector=TRUE)
    if(identical(old$relative_directory,relative)&&identical(old$cache_key,status$cache_key)&&
      identical(old$fit_status,status$status)&&identical(old$fit_status_sha256,receipt_hash))return(invisible(NULL))
  }
  write_json(list(relative_directory=relative,cache_key=status$cache_key,fit_status=status$status,
    fit_status_sha256=receipt_hash,selected_at=stamp()),pointer_path)
}
canonical_terms<-function(x)sub("^offset\\((.*)\\)$","\\1",x)
read_inputs <- function(scale) {
  node_path <- file.path(input_root,"nodes.csv"); matrix_path <- file.path(input_root,paste0("adjacency_",scale,".csv"))
  nodes <- read.csv(node_path,check.names=FALSE,fileEncoding="UTF-8-BOM")
  d <- read.csv(matrix_path,check.names=FALSE,fileEncoding="UTF-8-BOM")
  a <- as.matrix(d[-1L]); storage.mode(a)<-"double"; rownames(a)<-d[[1L]]
  stopifnot(all(c("actor_id","name","Mentions","role_model","role_descriptive","main_role_cameo","assignment_method","unresolved_reason") %in% names(nodes)), !anyDuplicated(nodes$actor_id),
    identical(rownames(a),colnames(a)), setequal(nodes$actor_id,rownames(a)), all(a==t(a)), all(diag(a)==0), all(a>=0), all(a==round(a)))
  nodes <- nodes[match(rownames(a),nodes$actor_id),,drop=FALSE]
  stopifnot(setequal(nodes$actor_id,role_freeze$manifest$actor_ids),nrow(nodes)==117L,!anyNA(nodes$main_role_cameo),
    all(nzchar(nodes$main_role_cameo)),!any(nodes$main_role_cameo=="Multiple"),reference_role %in% nodes$main_role_cameo,
    all(grepl("^[A-Z]{3}$|^Unknown$",nodes$main_role_cameo)))
  audit<-read.csv(role_freeze$files$main_role_cameo$path,check.names=FALSE,fileEncoding="UTF-8-BOM")
  stopifnot(all(c("actor_id","main_role_cameo") %in% names(audit)),!anyDuplicated(audit$actor_id),nrow(audit)==117L,
    setequal(audit$actor_id,nodes$actor_id),identical(nodes$main_role_cameo,audit$main_role_cameo[match(nodes$actor_id,audit$actor_id)]))
  observed_sizes<-table(nodes$main_role_cameo);declared_sizes<-unlist(role_freeze$manifest$role_counts)
  stopifnot(setequal(names(observed_sizes),names(declared_sizes)),all(as.integer(observed_sizes)==as.integer(declared_sizes[names(observed_sizes)])),
    sum(nodes$Mentions)==578L,nrow(a)==117L,sum(a[upper.tri(a)]>0)==c(sentence=128L,paragraph=196L,report=887L)[[scale]])
  g <- igraph::graph_from_adjacency_matrix(a,mode="undirected",weighted=TRUE,diag=FALSE)
  net <- network::network((a>0)*1L,directed=FALSE,loops=FALSE,ignore.eval=TRUE)
  network::set.vertex.attribute(net,"vertex.names",nodes$actor_id)
  network::set.vertex.attribute(net,"main_role_cameo",nodes$main_role_cameo)
  roles<-sort(unique(nodes$main_role_cameo));sizes<-table(factor(nodes$main_role_cameo,levels=roles))
  matching_roles<-roles[as.integer(sizes)>=2L]
  x<-list(nodes=nodes,a=a,g=g,net=net,roles=roles,matching_roles=matching_roles,omitted_matching_roles=setdiff(roles,matching_roles),
    input_hashes=list(nodes=hash(node_path),adjacency=hash(matrix_path),main_role_cameo=role_freeze$files$main_role_cameo$sha256,
      role_freeze_manifest=role_freeze$sha256))
  x$preflight<-dyad_design_preflight(x)
  x
}
dyad_design_preflight <- function(x) {
  pairs<-utils::combn(seq_len(nrow(x$a)),2L);r<-x$nodes$main_role_cameo
  columns<-list(edges=rep(1L,ncol(pairs)))
  for(code in setdiff(x$roles,reference_role))columns[[paste0("nodefactor.main_role_cameo.",code)]]<-as.integer(r[pairs[1L,]]==code)+as.integer(r[pairs[2L,]]==code)
  for(code in x$matching_roles)columns[[paste0("nodematch.main_role_cameo.",code)]]<-as.integer(r[pairs[1L,]]==code&r[pairs[2L,]]==code)
  design<-do.call(cbind,columns);y<-as.numeric(x$a[t(pairs)]>0)
  observed<-as.numeric(crossprod(design,y));names(observed)<-colnames(design)
  upper<-colSums(design);boundary<-ifelse(observed==0,"lower_boundary",ifelse(observed==upper,"upper_boundary","interior"))
  stats<-data.frame(term=colnames(design),observed=observed,lower_bound=0,upper_bound=upper,support_status=boundary)
  rank_check<-function(z) {
    if(!ncol(z))return(list(columns=0L,rank=0L,redundant=character(),full_rank=TRUE))
    if(!nrow(z))return(list(columns=ncol(z),rank=0L,redundant=colnames(z),full_rank=FALSE))
    q<-qr(z,tol=1e-10,LAPACK=FALSE)
    list(columns=ncol(z),rank=q$rank,redundant=if(q$rank<ncol(z))colnames(z)[q$pivot[(q$rank+1L):ncol(z)]] else character(),full_rank=q$rank==ncol(z))
  }
  checks<-list()
  for(stage in 1:3) {
    keep<-if(stage==1L)"edges" else if(stage==2L)c("edges",paste0("nodefactor.main_role_cameo.",setdiff(x$roles,reference_role))) else colnames(design)
    z<-design[,keep,drop=FALSE];b<-boundary[match(keep,colnames(design))]
    fixed<-rep(NA_integer_,nrow(z))
    for(j in which(b!="interior")) {
      affected<-z[,j]>0;value<-if(b[j]=="lower_boundary")0L else 1L
      if(any(!is.na(fixed[affected])&fixed[affected]!=value))stop("Contradictory boundary-support constraints in preflight.")
      fixed[affected]<-value
    }
    free<-z[is.na(fixed),b=="interior",drop=FALSE]
    checks[[as.character(stage)]]<-list(unrestricted=rank_check(z),restricted=rank_check(free),
      free_dyads=sum(is.na(fixed)),fixed_absent_dyads=sum(fixed==0L,na.rm=TRUE),fixed_present_dyads=sum(fixed==1L,na.rm=TRUE),
      boundary_terms=keep[b!="interior"])
  }
  list(statistics=stats,checks=checks,singleton_matching_omissions=x$omitted_matching_roles,
    rule="Matching terms with fewer than two actors are omitted; all actors and applicable main effects remain. Any further exact design dependency blocks the affected model rather than silently changing terms.")
}
describe <- function(x,scale,folder) {
  set.seed(134L) # Stabilize ARPACK starts and serialized final digits across rebuilds.
  g<-x$g; a<-x$a; n<-x$nodes; comp<-igraph::components(g)
  cent <- data.frame(scale=scale,actor_id=n$actor_id,name=n$name,main_role_cameo=n$main_role_cameo,role_model=n$role_model,role_descriptive=n$role_descriptive,Mentions=n$Mentions,
    Degree=as.numeric(igraph::degree(g,loops=FALSE)),
    Betweenness=as.numeric(igraph::betweenness(g,directed=FALSE,weights=NA,normalized=FALSE)),
    Eigenvector=as.numeric(igraph::eigen_centrality(g,directed=FALSE,weights=NA)$vector))
  cent<-cent[order(-cent$Degree,-cent$Betweenness,cent$name),];cent$degree_rank<-seq_len(nrow(cent))
  write_csv(cent,file.path(folder,"centrality.csv"));write_csv(head(cent,20L),file.path(folder,"centrality_top20.csv"))
  ns<-data.frame(scale=scale,nodes=nrow(a),edges=sum(a[upper.tri(a)]>0),total_weight=sum(a[upper.tri(a)]),
    density=igraph::edge_density(g,loops=FALSE),components=comp$no,isolates=sum(igraph::degree(g)==0),largest_component=max(comp$csize),
    clustering=igraph::transitivity(g,type="globalundirected",isolates="zero"),triangles=sum(igraph::count_triangles(g))/3,mean_degree=mean(igraph::degree(g)))
  write_csv(ns,file.path(folder,"network_summary.csv"))
  write_csv(data.frame(scale=scale,measure=c("Degree","Betweenness","Eigenvector"),centralization=c(
    igraph::centr_degree(g,mode="all",loops=FALSE,normalized=TRUE)$centralization,
    igraph::centr_betw(g,directed=FALSE,normalized=TRUE)$centralization,
    igraph::centr_eigen(g,directed=FALSE,normalized=TRUE)$centralization)),file.path(folder,"centralization.csv"))
  roles<-x$roles; mixes<-list(); pre<-list()
  for(i in seq_along(roles)) for(j in i:length(roles)) {
    ix<-which(n$main_role_cameo==roles[i]);jx<-which(n$main_role_cameo==roles[j]); z<-a[ix,jx,drop=FALSE]
    vals<-if(i==j) z[upper.tri(z)] else as.numeric(z)
    mixes[[length(mixes)+1L]]<-data.frame(scale=scale,role_a=roles[i],role_b=roles[j],possible_dyads=length(vals),ties=sum(vals>0),total_weight=sum(vals))
    if(i==j) pre[[length(pre)+1L]]<-data.frame(scale=scale,role=roles[i],actors=length(ix),possible_within=length(vals),observed_within=sum(vals>0),
      incident_degree_sum=sum((a>0)[ix,,drop=FALSE]),all_members_isolates=all(rowSums(a>0)[ix]==0),matching_term_included=roles[i] %in% x$matching_roles,
      boundary=if(length(vals)==0) "structurally_unidentifiable" else if(!any(vals>0)) "lower_boundary" else if(all(vals>0)) "upper_boundary" else "interior")
  }
  write_csv(do.call(rbind,mixes),file.path(folder,"role_mixing.csv"));write_csv(do.call(rbind,pre),file.path(folder,"boundary_preflight.csv"))
  write_csv(x$preflight$statistics,file.path(folder,"dyad_independent_sufficient_statistics.csv"))
  write_json(x$preflight,file.path(folder,"identifiability_preflight.json"))
  terms<-rbind(data.frame(term=paste0("nodefactor.main_role_cameo.",roles),role=roles,type="main_effect",included=roles!=reference_role,
    reason=ifelse(roles==reference_role,"reference_category","requested")),
    data.frame(term=paste0("nodematch.main_role_cameo.",roles),role=roles,type="within_role_matching",included=roles %in% x$matching_roles,
      reason=ifelse(roles %in% x$matching_roles,"requested","unidentifiable_singleton_omitted")))
  write_csv(terms,file.path(folder,"role_term_inventory.csv"))
  saveRDS(x$net,file.path(folder,"network.rds"))
  write_json(list(scale=scale,input_hashes=x$input_hashes,centrality="Raw degree, unnormalised unweighted betweenness, unweighted eigenvector",role_reference=reference_role,
    role_attribute="main_role_cameo",role_source="Frozen author-approved public role table",omitted_singleton_matching=x$omitted_matching_roles,created_at=stamp()),file.path(folder,"input_manifest.json"))
}
coefficient_export <- function(fit,stage,scale,status,x) {
  cf<-stats::coef(fit); sm<-tryCatch(summary(fit)$coefficients,error=function(e) NULL)
  se<-p<-rep(NA_real_,length(cf));names(se)<-names(p)<-names(cf)
  if(!is.null(sm)) { ii<-match(names(cf),rownames(sm)); se<-sm[ii,2L]; p<-sm[ii,ncol(sm)] }
  boundary<-is.infinite(cf);unidentified<-is.na(cf)
  if(length(fit$estimable)==length(cf))unidentified<-unidentified|(!fit$estimable&!boundary)
  se[boundary|unidentified]<-NA_real_;p[boundary|unidentified]<-NA_real_
  # Failed numerical fits are retained as attempts but provide no accepted Wald inference.
  if(!status$numerical_criterion_met) {se[]<-NA_real_;p[]<-NA_real_}
  result<-data.frame(scale=scale,model=stage,term=canonical_terms(names(cf)),estimate=unname(cf),std_error=unname(se),p_value=unname(p),
    parameter_status=ifelse(unidentified,"unidentifiable",ifelse(boundary,ifelse(cf<0,"boundary_lower","boundary_upper"),if(status$numerical_criterion_met) "finite" else "numerically_unresolved")),
    inferential_scope=ifelse(unidentified,"No Wald inference; not identifiable",ifelse(boundary,"No Wald inference; observed support boundary",if(status$numerical_criterion_met) "Conditional association; assess GOF" else "No accepted inference")))
  if(stage>=3L&&length(x$omitted_matching_roles)) {
    result<-rbind(result,data.frame(scale=scale,model=stage,term=paste0("nodematch.main_role_cameo.",x$omitted_matching_roles),
      estimate=NA_real_,std_error=NA_real_,p_value=NA_real_,parameter_status="unidentifiable_singleton_omitted",
      inferential_scope="No possible within-category dyad; term omitted, actor retained; not a zero or negative finding"))
  }
  result
}
fit_stage <- function(x,scale,stage,folder,previous=NULL) {
  sd<-file.path(folder,paste0("model_",stage));dir.create(sd,recursive=TRUE,showWarnings=FALSE)
  actor_network<-x$net;main_codes<-setdiff(x$roles,reference_role);matching_codes<-x$matching_roles
  scientific_form<-switch(as.character(stage),
    "1"=actor_network~edges,
    "2"=actor_network~edges+nodefactor("main_role_cameo",levels=main_codes),
    "3"=actor_network~edges+nodematch("main_role_cameo",diff=TRUE,levels=matching_codes)+nodefactor("main_role_cameo",levels=main_codes),
    "4"=actor_network~edges+nodematch("main_role_cameo",diff=TRUE,levels=matching_codes)+nodefactor("main_role_cameo",levels=main_codes)+gwesp(0.3,fixed=TRUE))
  upper_terms<-x$preflight$statistics$term[x$preflight$statistics$support_status=="upper_boundary"]
  upper_indices<-which(paste0("nodematch.main_role_cameo.",matching_codes) %in% upper_terms)
  form<-scientific_form
  if(stage>=3L&&length(upper_indices))form<-if(stage==3L)
    actor_network~edges+offset(nodematch("main_role_cameo",diff=TRUE,levels=matching_codes),upper_indices)+nodefactor("main_role_cameo",levels=main_codes) else
    actor_network~edges+offset(nodematch("main_role_cameo",diff=TRUE,levels=matching_codes),upper_indices)+nodefactor("main_role_cameo",levels=main_codes)+gwesp(0.3,fixed=TRUE)
  settings<-list(seed=123L,drop=TRUE,MCMLE_maxit=60L,burnin=65536L,interval=1024L,samplesize=4096L,effective_size=512L,confidence=.99,solver="glpk",GOF_nsim=1000L)
  if(stage==4L){settings$checkpoint_enabled<-checkpoint_enabled;settings$parallel<-parallel_recipe}
  settings$initialization<-if(stage==4L)"stage3_plus_zero_gwesp" else "dyad_independent_MLE"
  if(stage>=3L)settings$boundary_handling<-"Exact positive-infinite partial offsets for known upper matching boundaries; native automatic negative-infinite offsets for lower boundaries; original unconstrained-dyad nobs convention."
  if(stage==4L&&!is.null(retry_recipe))for(k in names(retry_recipe$settings))settings[[k]]<-retry_recipe$settings[[k]]
  if(stage==4L&&!length(attempt_id)&&file.exists(file.path(dirname(sd),"attempt_manifest.json"))) {
    # A default rebuild reuses the explicitly selected retry's recorded recipe;
    # it must not compare that accepted fit to the initial attempt's controls.
    recorded_attempt<-read_json(file.path(dirname(sd),"attempt_manifest.json"),simplifyVector=TRUE)
    stopifnot(identical(recorded_attempt$role_freeze_sha256,role_freeze$sha256),identical(recorded_attempt$scale,scale),
      recorded_attempt$wallclock_limit_minutes==time_limit_minutes,recorded_attempt$maximum_retry_count==1L)
    if(!is.null(recorded_attempt$retry_recipe))for(k in names(recorded_attempt$retry_recipe$settings))settings[[k]]<-recorded_attempt$retry_recipe$settings[[k]]
  }
  scientific_terms<-c("edges",if(stage>=3L)paste0("nodematch.main_role_cameo.",matching_codes),if(stage>=2L)paste0("nodefactor.main_role_cameo.",main_codes),if(stage==4L)"gwesp.fixed.0.3")
  expected_terms<-ifelse(scientific_terms %in% upper_terms & stage>=3L,paste0("offset(",scientific_terms,")"),scientific_terms)
  known_boundaries<-x$preflight$statistics[x$preflight$statistics$term %in% scientific_terms&x$preflight$statistics$support_status!="interior",,drop=FALSE]
  key<-digest::digest(list(inputs=x$input_hashes,scale=scale,stage=stage,formula=paste(deparse(form),collapse=" "),
    reference=reference_role,main_codes=main_codes,matching_codes=matching_codes,singleton_matching_omissions=x$omitted_matching_roles,settings=settings,
    ergm=as.character(packageVersion("ergm")),runtime_limit_minutes=if(stage==4L)time_limit_minutes else NULL,spec_version=if(stage==4L)"paragraph_psock_exact_face_v1" else if(stage>=3L)"public_exact_face_v1" else "public_dyad_independent_v1"),algo="sha256")
  receipt_path<-file.path(sd,"fit_status.json"); model_path<-file.path(sd,"model.rds")
  fit<-NULL;status<-NULL
  if(file.exists(receipt_path)) {
    old<-jsonlite::read_json(receipt_path,simplifyVector=TRUE)
    if(!identical(old$cache_key,key))stop("Existing model cache has different inputs/specification; preserve it and use a separately recorded attempt directory.")
    if(old$status %in% c("NUMERICAL_FAILURE","STOPPED_RESOURCE_LIMIT","INTERRUPTED","SUPERSEDED_AUTHOR_POLICY_CHANGE","INVALID_UNHANDLED_UPPER_BOUNDARY","STOPPED_UNHANDLED_UPPER_BOUNDARY","UNHANDLED_SUPPORT_BOUNDARY","NOT_RUN_PREDECESSOR_UNAVAILABLE","NONIDENTIFIABLE_SPECIFICATION","UNEXPECTED_TERM_SET")) {
      if(retry_failed)stop("This attempt already has a terminal status. Choose a fresh --attempt ID to preserve it.")
      message(scale," stage ",stage,": reusing recorded terminal status ",old$status,"; no new fit requested")
      return(list(fit=NULL,status=old))
    }
    if(identical(old$status,"RUNNING"))stop("This attempt is recorded as running; inspect its process/status rather than silently starting another fit.")
    if(isTRUE(old$numerical_criterion_met)&&file.exists(model_path)) {
      stopifnot(identical(hash(model_path),old$model_sha256),identical(hash(file.path(sd,"coefficients.csv")),old$coefficients_sha256))
      fit<-readRDS(model_path);status<-old
      stopifnot(identical(names(coef(fit)),expected_terms),identical(as.character(network::get.vertex.attribute(fit$network,"main_role_cameo")),x$nodes$main_role_cameo))
      message(scale," stage ",stage,": reusing verified saved fit")
    }
  }
  if(is.null(fit)) {
    if(reuse_only)stop("Reuse-only verification found no reusable saved fit; estimation is prohibited.")
    check<-x$preflight$checks[[as.character(min(stage,3L))]]
    if(!isTRUE(check$unrestricted$full_rank)||!isTRUE(check$restricted$full_rank)) {
      status<-list(scale=scale,model=stage,status="NONIDENTIFIABLE_SPECIFICATION",numerical_criterion_met=FALSE,
        error="Additional exact dyad-design dependency beyond the declared singleton-matching omission. No silent term removal or category recoding is authorized.",
        cache_key=key,input_hashes=x$input_hashes,preflight=check,formula=paste(deparse(form),collapse=" "),settings=settings)
      write_json(status,receipt_path);return(list(fit=NULL,status=status))
    }
    if(stage==4L&&is.null(previous)) {
      status<-list(scale=scale,model=stage,status="NOT_RUN_PREDECESSOR_UNAVAILABLE",numerical_criterion_met=FALSE,cache_key=key,input_hashes=x$input_hashes,
        error="No accepted stage-3 initializer is available; no alternate initialization is silently substituted.")
      write_json(status,receipt_path);return(list(fit=NULL,status=status))
    }
    start<-if(stage==4L&&settings$initialization=="stage3_plus_zero_gwesp")c(stats::coef(previous),gwesp.fixed.0.3=0) else NULL
    if(stage==4L&&checkpoint_enabled)dir.create(file.path(sd,"checkpoints"),recursive=TRUE,showWarnings=FALSE)
    control<-if(stage==4L) ergm::control.ergm(seed=123L,drop=settings$drop,init=start,init.method=if(settings$initialization=="full_model_MPLE")"MPLE" else NULL,
      MCMLE.maxit=settings$MCMLE_maxit,MCMC.burnin=settings$burnin,MCMC.interval=settings$interval,
      MCMC.samplesize=settings$samplesize,MCMC.effectiveSize=settings$effective_size,MCMLE.confidence=.99,MCMLE.steplength.solver="glpk",
      parallel=workers,parallel.type="PSOCK",parallel.version.check=TRUE,parallel.inherit.MT=FALSE,checkpoint=if(checkpoint_enabled)file.path(sd,"checkpoints","step_%03d.RData") else NULL) else ergm::control.ergm(seed=123L,drop=settings$drop)
    resolved_names<-intersect(c("MCMC.burnin","MCMC.interval","MCMC.samplesize","MCMC.effectiveSize","MCMLE.burnin","MCMLE.interval","MCMLE.samplesize","MCMLE.effectiveSize","MCMLE.maxit","MCMLE.confidence","MCMLE.steplength.solver","MCMLE.samplesize.min","MCMLE.samplesize.per_theta","parallel","parallel.type","parallel.version.check","parallel.inherit.MT","checkpoint"),names(control))
    write_json(list(requested=settings,resolved=unclass(control[resolved_names])),file.path(sd,"numerical_control.json"))
    write_json(list(scale=scale,model=stage,status="RUNNING",cache_key=key,input_hashes=x$input_hashes,
      formula=paste(deparse(form),collapse=" "),scientific_formula=paste(deparse(scientific_form),collapse=" "),
      main_codes=main_codes,matching_codes=matching_codes,omitted_singleton_matching=x$omitted_matching_roles,
      settings=settings,source_path=source_relative_path,source_sha256=hash(script),wallclock_limit_minutes=if(stage==4L)role_freeze$wallclock_minutes else NULL,
      initialization=settings$initialization,retry_recipe_sha256=if(stage==4L&&length(retry_recipe_path))hash(retry_recipe_path) else NULL,started_at=stamp()),receipt_path)
    warnings<-character();error<-NULL;interrupted<-FALSE;began<-Sys.time()
    message(scale," stage ",stage,": starting at ",stamp())
    old_log_lines<-if(file.exists(file.path(sd,"fit.log")))length(readLines(file.path(sd,"fit.log"),warn=FALSE)) else 0L
    logcon<-file(file.path(sd,"fit.log"),open="at");sink(logcon,split=TRUE);sink(logcon,type="message")
    if(stage==4L)setTimeLimit(cpu=Inf,elapsed=role_freeze$wallclock_minutes*60,transient=TRUE)
    fit_call<-function(){set.seed(123L);ergm::ergm(form,control=control,
      offset.coef=if(stage>=3L&&length(upper_indices))rep(Inf,length(upper_indices)) else NULL)}
    fit<-tryCatch(withCallingHandlers(if(stage==4L)with_paragraph_cluster(control,"fit",sd,fit_call()) else fit_call(),warning=function(w){warnings<<-c(warnings,conditionMessage(w))}),
      error=function(e){error<<-conditionMessage(e);NULL},
      interrupt=function(e){interrupted<<-TRUE;error<<-"External interrupt received during this bounded attempt.";NULL},
      finally={if(stage==4L)setTimeLimit(cpu=Inf,elapsed=Inf,transient=FALSE)})
    sink(type="message");sink();close(logcon)
    iterations<-if(!is.null(fit$iterations))as.integer(fit$iterations) else NA_integer_
    current_log<-readLines(file.path(sd,"fit.log"),warn=FALSE)
    if(old_log_lines>0L)current_log<-tail(current_log,max(0L,length(current_log)-old_log_lines))
    stopping_evidence<-if(stage==4L)grep("Converged with 99% confidence.",current_log,value=TRUE,fixed=TRUE) else "Dyad-independent maximum likelihood estimation"
    numerical<-!is.null(fit)&&!isTRUE(fit$failure)&&(stage!=4L||(!is.na(iterations)&&iterations<=settings$MCMLE_maxit&&length(stopping_evidence)>0L))
    unexpected_terms<-!is.null(fit)&&!identical(names(stats::coef(fit)),expected_terms)
    wrong_boundaries<-character()
    if(!is.null(fit)&&nrow(known_boundaries)) {
      mapped<-setNames(coef(fit),canonical_terms(names(coef(fit))))[known_boundaries$term]
      required_sign<-ifelse(known_boundaries$support_status=="upper_boundary",1,-1)
      wrong_boundaries<-known_boundaries$term[is.na(mapped)|!is.infinite(mapped)|sign(mapped)!=required_sign]
    }
    nonexistent_mle<-any(grepl("MPLE does not exist|MLE is poorly defined",warnings,ignore.case=TRUE))
    unidentifiable<-character()
    if(!is.null(fit)) {
      missing_identification<-is.na(stats::coef(fit))
      if(length(fit$estimable)==length(coef(fit)))missing_identification<-missing_identification|(!fit$estimable&!is.infinite(stats::coef(fit)))
      unidentifiable<-names(stats::coef(fit))[missing_identification]
    }
    if(unexpected_terms||length(unidentifiable)||length(wrong_boundaries)||nonexistent_mle)numerical<-FALSE
    boundary<-if(!is.null(fit))canonical_terms(names(stats::coef(fit)))[is.infinite(stats::coef(fit))] else character()
    if(length(wrong_boundaries))error<-paste("Known support-boundary coefficients were not represented by their required signed infinity:",paste(wrong_boundaries,collapse=", "))
    if(nonexistent_mle)error<-paste("The package reported a nonexistent or poorly defined MLE.",error)
    elapsed<-as.numeric(difftime(Sys.time(),began,units="secs"))
    resource_limited<-(!is.null(error)&&grepl("elapsed time limit",error,fixed=TRUE))||(stage==4L&&interrupted&&elapsed>=role_freeze$wallclock_minutes*60)
    status<-list(scale=scale,model=stage,status=if(resource_limited)"STOPPED_RESOURCE_LIMIT" else if(interrupted)"INTERRUPTED" else if(unexpected_terms)"UNEXPECTED_TERM_SET" else if(length(wrong_boundaries))"UNHANDLED_SUPPORT_BOUNDARY" else if(length(unidentifiable))"NONIDENTIFIABLE_SPECIFICATION" else if(!numerical)"NUMERICAL_FAILURE" else if(length(boundary))"CONVERGED_WITH_BOUNDARY_PARAMETERS" else "NUMERICAL_CRITERION_MET",
      numerical_criterion_met=numerical,stopping_evidence=stopping_evidence,boundary_terms=boundary,unidentifiable_terms=unidentifiable,iterations=iterations,elapsed_seconds=as.numeric(difftime(Sys.time(),began,units="secs")),
      warnings=unique(warnings),error=error,cache_key=key,input_hashes=x$input_hashes,source_path=source_relative_path,source_sha256=hash(script),
      formula=paste(deparse(form),collapse=" "),scientific_formula=paste(deparse(scientific_form),collapse=" "),settings=settings,
      main_codes=main_codes,matching_codes=matching_codes,omitted_singleton_matching=x$omitted_matching_roles,expected_terms=expected_terms,scientific_terms=scientific_terms,
      known_boundaries=known_boundaries,unhandled_boundary_terms=wrong_boundaries,
      wallclock_limit_minutes=if(stage==4L)role_freeze$wallclock_minutes else NULL,
      retry_recipe_sha256=if(stage==4L&&length(retry_recipe_path))hash(retry_recipe_path) else NULL,finished_at=stamp(),
      stop_mechanism=if(resource_limited&&interrupted)"external_interrupt_after_runtime_ceiling" else if(resource_limited)"R_elapsed_time_limit" else if(interrupted)"external_interrupt" else NULL,
      interpretation="Finite terms are conditional associations. Boundary parameters have no finite Wald inference. Numerical convergence does not establish goodness of fit.")
    if(!is.null(fit)) {
      saveRDS(fit,model_path)
      writeLines(capture.output(summary(fit)),file.path(sd,"summary.txt"))
      write_csv(coefficient_export(fit,stage,scale,status,x),file.path(sd,"coefficients.csv"))
      fitrow<-data.frame(scale=scale,model=stage,AIC=tryCatch(AIC(fit),error=function(e)NA_real_),BIC=tryCatch(BIC(fit),error=function(e)NA_real_),
        logLik=tryCatch(as.numeric(logLik(fit)),error=function(e)NA_real_),numerical_criterion_met=numerical,boundary_parameter_count=length(boundary))
      fitrow$finite_parameter_df<-as.integer(attr(logLik(fit),"df"));fitrow$nobs_package<-nobs(fit)
      fitrow$logLik_nobs<-as.integer(attr(logLik(fit),"nobs"));fitrow$BIC_nobs<-fitrow$logLik_nobs
      fitrow$free_dyads_on_boundary_face<-x$preflight$checks[[as.character(min(stage,3L))]]$free_dyads
      write_csv(fitrow,file.path(sd,"model_fit.csv"))
    }
    if(file.exists(model_path))status$model_sha256<-hash(model_path)
    if(file.exists(file.path(sd,"coefficients.csv")))status$coefficients_sha256<-hash(file.path(sd,"coefficients.csv"))
    write_json(status,receipt_path)
  }
  if(!is.null(fit)&&isTRUE(status$numerical_criterion_met)) {
    if(stage==4L&&!file.exists(file.path(sd,"mcmc_ess.csv"))) {
      tryCatch({
        grDevices::pdf(file.path(sd,"mcmc_diagnostics.pdf"),width=10,height=8)
        txt<-capture.output(ergm::mcmc.diagnostics(fit));grDevices::dev.off()
        writeLines(txt,file.path(sd,"mcmc_diagnostics.txt"))
        ess<-coda::effectiveSize(fit$sample)
        write_csv(data.frame(term=names(ess),effective_sample_size=as.numeric(ess)),file.path(sd,"mcmc_ess.csv"))
      },error=function(e){if(grDevices::dev.cur()>1L)grDevices::dev.off();writeLines(conditionMessage(e),file.path(sd,"mcmc_diagnostics_error.txt"))})
    }
    gof_path<-file.path(sd,"gof.rds");gof_status_path<-file.path(sd,"gof_status.json")
    gof_receipt<-if(file.exists(gof_status_path))jsonlite::read_json(gof_status_path,simplifyVector=TRUE) else NULL
    valid_gof<-file.exists(gof_path)&&!is.null(gof_receipt)&&identical(gof_receipt$cache_key,key)&&identical(gof_receipt$status,"COMPLETE")
    if(stage==4L&&!valid_gof) {
      if(reuse_only)stop("Reuse-only verification found no valid saved GOF result; simulation is prohibited.")
      message(scale," stage ",stage,": simulating 1000 GOF networks")
      write_json(list(status="RUNNING",simulations=1000L,cache_key=key,started_at=stamp()),gof_status_path)
      gwarnings<-character();gerror<-NULL
      gof_control<-ergm::control.gof.ergm(nsim=1000L,seed=123L,parallel=workers,parallel.type="PSOCK",
        parallel.version.check=TRUE,parallel.inherit.MT=FALSE)
      write_json(list(requested_simulations=1000L,seed=123L,parallel=parallel_recipe,resolved=unclass(gof_control)),file.path(sd,"gof_control.json"))
      gof<-tryCatch(withCallingHandlers(with_paragraph_cluster(gof_control,"gof",sd,{
        set.seed(123L);ergm::gof(fit,GOF=~degree+espartners+triadcensus,control=gof_control)
      }),warning=function(w){gwarnings<<-c(gwarnings,conditionMessage(w))}),error=function(e){gerror<<-conditionMessage(e);NULL},
        interrupt=function(e){gerror<<-"External interrupt received during parallel GOF.";NULL})
      if(!is.null(gof)) {
        saveRDS(gof,gof_path);writeLines(capture.output(print(gof)),file.path(sd,"gof.txt"))
        grDevices::pdf(file.path(sd,"gof.pdf"),width=8,height=10);par(mfrow=c(3,1));plot(gof);grDevices::dev.off()
        # Retain raw observed/simulation arrays, avoiding interpretation from rounded plot values.
        for(component in intersect(c("degree","espartners","triadcensus"),names(gof))) {
          z<-gof[[component]];if(is.matrix(z)||is.data.frame(z))write_csv(as.data.frame(z),file.path(sd,paste0("gof_",component,".csv")))
        }
      }
      write_json(list(status=if(is.null(gof))"FAILED" else "COMPLETE",simulations=1000L,cache_key=key,warnings=unique(gwarnings),error=gerror,
        assessment="Observed and simulated distributions must be reviewed separately from numerical convergence.",finished_at=stamp()),gof_status_path)
    }
  }
  list(fit=fit,status=status)
}
collect <- function() {
  for(scale in c("paragraph","sentence","report")) {
    manifest_path<-file.path(analysis_root,scale,"input_manifest.json")
    if(file.exists(manifest_path)) {
      current<-read_inputs(scale)
      saved<-read_json(manifest_path,simplifyVector=TRUE)
      if(!identical(saved$input_hashes,current$input_hashes))stop("Cannot collect results from a different input/role freeze: ",scale)
    }
  }
  for(filename in c("centrality.csv","network_summary.csv","centralization.csv","role_mixing.csv","boundary_preflight.csv")) {
    files<-file.path(analysis_root,c("paragraph","sentence","report"),filename);files<-files[file.exists(files)]
    if(length(files))write_csv(do.call(rbind,lapply(files,read.csv,check.names=FALSE)),file.path(analysis_root,filename))
  }
  coeff<-fitrows<-statuses<-list()
  for(scale in c("paragraph","sentence","report"))for(stage in 1:4) {
    p<-selected_model_folder(scale,stage)
    status_path<-file.path(p,"fit_status.json")
    if(file.exists(status_path)) {
      status<-read_json(status_path,simplifyVector=TRUE)
      if(!identical(status$input_hashes$role_freeze_manifest,role_freeze$sha256))stop("Cannot collect stale role-model fit: ",scale," stage ",stage)
      status$selected_directory<-substring(gsub("\\\\","/",p),nchar(gsub("\\\\","/",analysis_root))+2L)
      statuses[[paste(scale,stage,sep="_")]]<-status
    }
    if(file.exists(file.path(p,"coefficients.csv")))coeff[[length(coeff)+1L]]<-read.csv(file.path(p,"coefficients.csv"),check.names=FALSE)
    if(file.exists(file.path(p,"model_fit.csv"))) {
      row<-read.csv(file.path(p,"model_fit.csv"),check.names=FALSE)
      if(!"finite_parameter_df" %in% names(row)) {
        saved_fit<-readRDS(file.path(p,"model.rds"))
        row$finite_parameter_df<-as.integer(attr(logLik(saved_fit),"df"));row$nobs_package<-nobs(saved_fit)
        row$free_dyads_on_boundary_face<-read_inputs(scale)$preflight$checks[[as.character(min(stage,3L))]]$free_dyads
      }
      if(!"logLik_nobs" %in% names(row)) {
        saved_fit<-readRDS(file.path(p,"model.rds"))
        row$logLik_nobs<-as.integer(attr(logLik(saved_fit),"nobs"));row$BIC_nobs<-row$logLik_nobs
      }
      row<-row[,c("scale","model","AIC","BIC","logLik","numerical_criterion_met","boundary_parameter_count",
        "finite_parameter_df","nobs_package","logLik_nobs","BIC_nobs","free_dyads_on_boundary_face")]
      fitrows[[length(fitrows)+1L]]<-row
    }
  }
  if(length(coeff))write_csv(do.call(rbind,coeff),file.path(analysis_root,"coefficients.csv"))
  if(length(fitrows))write_csv(do.call(rbind,fitrows),file.path(analysis_root,"model_fit.csv"))
  closed_policy<-if(file.exists(policy_closeout_path))read_json(policy_closeout_path,simplifyVector=TRUE) else NULL
  write_json(list(updated_at=stamp(),role_freeze_sha256=role_freeze$sha256,capacity_policy="all_recorded_capacities",
    policy_status=if(!is.null(closed_policy)&&identical(closed_policy$role_freeze_sha256,role_freeze$sha256))closed_policy$status else "ACTIVE_FROZEN_POLICY",models=statuses),file.path(analysis_root,"model_status.json"))
}
if(!collect_only) {
  for(scale in scales) {
    folder<-file.path(analysis_root,scale);dir.create(folder,recursive=TRUE,showWarnings=FALSE)
    x<-read_inputs(scale)
    description_path<-file.path(folder,"input_manifest.json")
    description_current<-file.exists(description_path)&&identical(read_json(description_path,simplifyVector=TRUE)$input_hashes,x$input_hashes)&&
      all(file.exists(file.path(folder,c("centrality.csv","centrality_top20.csv","network_summary.csv","centralization.csv","role_mixing.csv","boundary_preflight.csv","identifiability_preflight.json","role_term_inventory.csv","network.rds"))))
    if(!description_current) {
      if(reuse_only)stop("Reuse-only verification found missing or stale descriptive products; regeneration is prohibited.")
      describe(x,scale,folder)
    }
    if(!prepare_only) {
      if(length(attempt_id)) {
        selected_path<-selected_model_folder(scale,4L)
        original_status_path<-file.path(selected_path,"fit_status.json")
        if(!file.exists(original_status_path))stop("A numerical retry requires a documented first attempt.")
        original_status<-read_json(original_status_path,simplifyVector=TRUE)
        stopifnot(identical(original_status$input_hashes,x$input_hashes))
        if(!original_status$status %in% c("NUMERICAL_FAILURE","STOPPED_RESOURCE_LIMIT","STOPPED_UNHANDLED_UPPER_BOUNDARY"))stop("Only a failed, resource-limited, or boundary-invalid initial full model is eligible for the authorized numerical retry.")
        existing_attempts<-list.files(file.path(folder,"attempts"),pattern="attempt_manifest.json",recursive=TRUE,full.names=TRUE)
        if(length(existing_attempts)>=1L)stop("The authorized maximum of one documented numerical retry per scale has been reached.")
        retry_folder<-file.path(folder,"attempts",attempt_id)
        dir.create(retry_folder,recursive=TRUE,showWarnings=FALSE)
        write_json(list(attempt_id=attempt_id,scale=scale,source_sha256=hash(script),role_freeze_sha256=role_freeze$sha256,
          previous_status=original_status$status,previous_error=original_status$error,previous_status_sha256=hash(original_status_path),
          retry_reason=if(!is.null(retry_recipe))retry_recipe$reason else if(original_status$status=="STOPPED_UNHANDLED_UPPER_BOUNDARY")
            "Correct the known REB maximum with the documented positive-infinite partial offset on the exact extended-MLE face; graph, roles, sufficient statistics and original sampler controls are unchanged." else
            "Explicitly requested bounded numerical retry of the unchanged scientific specification and controls.",
          retry_recipe=retry_recipe,retry_recipe_sha256=if(length(retry_recipe_path))hash(retry_recipe_path) else NULL,
          wallclock_limit_minutes=role_freeze$wallclock_minutes,maximum_retry_count=1L,created_at=stamp()),file.path(retry_folder,"attempt_manifest.json"))
      }
      previous<-NULL
      for(stage in seq_len(if(boundary_proof_only)3L else 4L)) {
        stage_folder<-if(stage==4L&&length(attempt_id))file.path(folder,"attempts",attempt_id) else if(stage==4L)dirname(selected_model_folder(scale,stage)) else folder
        result<-fit_stage(x,scale,stage,stage_folder,previous)
        if(stage==3L&&isTRUE(result$status$numerical_criterion_met))previous<-result$fit
        if(stage==4L)select_full_attempt(scale,file.path(stage_folder,"model_4"),result$status)
      }
    }
  }
  writeLines(capture.output(sessionInfo()),file.path(analysis_root,if(length(selected))paste0("sessionInfo_",selected,".txt") else "sessionInfo.txt"))
}
collect()
message("Public analysis invocation finished at ",stamp())
