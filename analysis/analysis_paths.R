# Shared read-only resolution of explicitly selected model attempts.
# A missing pointer always means the preserved initial attempt.
resolve_model_folder <- function(analysis_root,scale,stage) {
  base<-file.path(analysis_root,scale);pointer<-file.path(base,"model_4_selection.json")
  if(stage!=4L||!file.exists(pointer))return(file.path(base,paste0("model_",stage)))
  selection<-jsonlite::read_json(pointer,simplifyVector=TRUE)
  relative<-selection$relative_directory
  stopifnot(is.character(relative),length(relative)==1L,grepl("^(model_4|attempts/[a-zA-Z0-9_-]+/model_4)$",relative))
  folder<-file.path(base,relative);receipt_path<-file.path(folder,"fit_status.json")
  stopifnot(file.exists(receipt_path),identical(digest::digest(file=receipt_path,algo="sha256"),selection$fit_status_sha256))
  status<-jsonlite::read_json(receipt_path,simplifyVector=TRUE)
  stopifnot(identical(status$cache_key,selection$cache_key),identical(status$status,selection$fit_status))
  folder
}
