#!/usr/bin/env Rscript
# Inspection by default. Installation occurs only with explicit --restore.
script<-normalizePath(sub('^--file=','',grep('^--file=',commandArgs(FALSE),value=TRUE)),winslash='/')
environment_dir<-dirname(script);analysis_dir<-dirname(environment_dir)
args<-commandArgs(TRUE)
target<-Sys.getenv('NETWORK_OF_PEACE_R_LIBRARY',file.path(analysis_dir,'library'))
if(dir.exists(target)).libPaths(c(target,.libPaths()))
records<-read.csv(file.path(environment_dir,'package_versions.csv'),stringsAsFactors=FALSE)
installed<-vapply(records$Package,function(p)tryCatch(as.character(packageVersion(p)),error=function(e)NA_character_),character(1))
expected<-vapply(records$Version,function(v)as.character(package_version(v)),character(1))
ok<-!is.na(installed)&installed==expected
print(data.frame(package=records$Package,required=records$Version,installed=unname(installed),match=ok),row.names=FALSE)
cat('R required:4.6.1; current:',as.character(getRversion()),'\n')
if('--restore' %in% args){
  if(as.character(getRversion())!='4.6.1')stop('Use R4.6.1 before restoring this environment.')
  if(!requireNamespace('renv',quietly=TRUE))stop('Install renv explicitly first; see environment/README.md. This script does not bootstrap it automatically.')
  dir.create(target,recursive=TRUE,showWarnings=FALSE)
  renv::restore(project=analysis_dir,lockfile=file.path(environment_dir,'renv.lock'),library=target,prompt=FALSE)
  cat('Restore completed. Set NETWORK_OF_PEACE_R_LIBRARY to the restored library before running analysis.\n')
}else{
  cat('Inspection only; no packages installed. To request restoration, rerun with --restore.\n')
  if(!all(ok)||as.character(getRversion())!='4.6.1')quit(status=1L)
}
