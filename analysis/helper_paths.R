# Shared portable locations for read-only post-fit helpers.
invoked<-normalizePath(sub("^--file=","",grep("^--file=",commandArgs(FALSE),value=TRUE)),winslash="/",mustWork=TRUE)
package_root<-dirname(invoked);helper_args<-commandArgs(TRUE)
arg_value<-function(name,default=NULL){key<-paste0("--",name);eq<-grep(paste0("^",key,"="),helper_args,value=TRUE);i<-which(helper_args==key);if(length(eq))return(sub(paste0("^",key,"="),"",eq));if(length(i)){if(i==length(helper_args))stop("Missing option value.");return(helper_args[i+1L])};default}
run_id<-arg_value("run-id","reproduction");stopifnot(grepl("^[a-zA-Z0-9_-]+$",run_id))
output_parent<-arg_value("output",file.path(package_root,"runs"));run_root<-file.path(output_parent,run_id)
if(!dir.exists(run_root))stop("Run directory does not exist: ",run_id)
data_root<-file.path(package_root,"data")
extra_library<-Sys.getenv("NETWORK_OF_PEACE_R_LIBRARY","");if(nzchar(extra_library)).libPaths(c(extra_library,.libPaths()))
if(.Platform$OS.type=="windows")invisible(Sys.setlocale("LC_ALL","English_United States.utf8"))
