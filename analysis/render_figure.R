#!/usr/bin/env Rscript
# Re-render the released Figure1 from fixed display coordinates. No analysis,
# role change, layout recomputation, or manuscript overwrite occurs.
args<-commandArgs(TRUE)
script<-normalizePath(sub('^--file=','',grep('^--file=',commandArgs(FALSE),value=TRUE)),winslash='/')
root<-dirname(script);dat<-file.path(root,'data');fig<-dat
arg_value<-function(name,default){key<-paste0('--',name);v<-grep(paste0('^',key,'='),args,value=TRUE);i<-which(args==key);if(length(v))return(sub(paste0('^',key,'='),'',v));if(length(i))return(args[i+1L]);default}
work<-arg_value('output',file.path(root,'runs','paper_rebuild','figures'))
dir.create(work,recursive=TRUE,showWarnings=FALSE)
extra_library<-Sys.getenv('NETWORK_OF_PEACE_R_LIBRARY','');if(nzchar(extra_library)).libPaths(c(extra_library,.libPaths()))
if(.Platform$OS.type=='windows')invisible(Sys.setlocale('LC_ALL','English_United States.utf8'))
stopifnot(isTRUE(l10n_info()[['UTF-8']]))
suppressPackageStartupMessages({library(igraph);library(jsonlite);library(digest)})
stopifnot(as.character(packageVersion('igraph'))=='2.3.3')
read<-function(p)read.csv(p,check.names=FALSE,fileEncoding='UTF-8-BOM',stringsAsFactors=FALSE)
hash<-function(p)digest::digest(file=p,algo='sha256')
manifest_path<-file.path(dat,'input_manifest.json');manifest<-read_json(manifest_path,simplifyVector=FALSE)
for(entry in manifest$files){stopifnot(identical(hash(file.path(dat,entry$path)),entry$sha256))}
bound_paths<-file.path(dat,c('nodes.csv',paste0('adjacency_',c('sentence','paragraph','report'),'.csv'),'network_layout.csv','network_panel_summary.csv','network_viewports.csv','plot_configuration.json'))
before<-setNames(vapply(bound_paths,hash,character(1)),basename(bound_paths))
nodes<-read(file.path(dat,'nodes.csv'));saved<-read(file.path(fig,'network_layout.csv'))
stopifnot(nrow(nodes)==117L,!anyDuplicated(nodes$actor_id),sum(nodes$Mentions)==578L,
          identical(nodes$actor_id,saved$actor_id),identical(nodes$name,saved$name),
          identical(nodes$main_role_cameo,saved$main_role_cameo))
xy<-as.matrix(saved[,c('x','y')]);key<-saved$display_key
labs<-ifelse(is.na(key),'',as.character(key));labelled<-which(!is.na(key));labelled<-labelled[order(key[labelled])]
label_xy<-as.matrix(saved[labelled,c('label_x','label_y')])
stopifnot(identical(as.integer(key[labelled]),1:5),all(is.finite(xy)),all(is.finite(label_xy)))
palette<-c(GOV='#21618C',IGO='#148F77',INS='#B64632',REB='#D68375',LEG='#7D3C98',PTY='#A56917',
 CVL='#566573',MED='#AD326D',BUS='#236B40',COP='#4556A5',CRM='#643D2C',OPP='#B85C00',
 ELI='#66751F',JUD='#9B70B6',MIL='#293B56',Unknown='#C9CDD1')
roles<-names(palette)[names(palette)%in%unique(nodes$main_role_cameo)];colors<-palette[roles]
stopifnot(setequal(roles,unique(nodes$main_role_cameo)))
scales<-c('sentence','paragraph','report')
graphs<-setNames(lapply(scales,function(scale){
  d<-read(file.path(dat,paste0('adjacency_',scale,'.csv')))
  a<-as.matrix(d[-1]);rownames(a)<-d[[1]];storage.mode(a)<-'double'
  stopifnot(identical(rownames(a),colnames(a)),setequal(rownames(a),nodes$actor_id),all(a>=0),
            all(diag(a)==0),isTRUE(all.equal(a,t(a))))
  a<-a[nodes$actor_id,nodes$actor_id,drop=FALSE]
  graph_from_adjacency_matrix((a>0)*1,mode='undirected',diag=FALSE)
}),scales)
degrees<-lapply(graphs,degree);vertex_size<-function(d)2.6+sqrt(d)*.72
for(scale in scales){
  stopifnot(identical(as.numeric(degrees[[scale]]),as.numeric(saved[[paste0(scale,'_degree')]])),
    max(abs(vertex_size(degrees[[scale]])-saved[[paste0(scale,'_vertex_size')]]))<1e-12)
}
summaries<-do.call(rbind,lapply(scales,function(scale)data.frame(scale=scale,actors=vcount(graphs[[scale]]),
  edges=ecount(graphs[[scale]]),isolates=sum(degrees[[scale]]==0),max_degree=max(degrees[[scale]]))))
stopifnot(isTRUE(all.equal(summaries,read(file.path(fig,'network_panel_summary.csv')),check.attributes=FALSE)))
draw_callout<-function(origin,destination,label,cex=.84){
  segments(origin[1],origin[2],destination[1],destination[2],col='#45515C',lwd=.65)
  hw<-strwidth(label,cex=cex,font=2)*.7;hh<-strheight(label,cex=cex,font=2)*.7
  rect(destination[1]-hw,destination[2]-hh,destination[1]+hw,destination[2]+hh,col='white',border=NA)
  text(destination[1],destination[2],label,cex=cex,font=2,col='#17212B')
}
record_viewport<-function(panel){
  limits<-par('usr');inches<-par('pin')
  data.frame(panel=panel,plot_width_inches=inches[1],plot_height_inches=inches[2],
    xmin=limits[1],xmax=limits[2],ymin=limits[3],ymax=limits[4],
    x_inches_per_unit=inches[1]/diff(limits[1:2]),y_inches_per_unit=inches[2]/diff(limits[3:4]))
}
render<-function(path,include_b){
  png(path,width=1800,height=1800,res=300,pointsize=12,bg='white',type='cairo')
  layout(matrix(1:4,nrow=2,byrow=TRUE));viewports<-list()
  for(i in seq_along(scales)){
    scale<-scales[i];d<-degrees[[scale]];g<-graphs[[scale]]
    par(mar=c(.15,.3,2.5,.3),family='sans',xaxs='i',yaxs='i')
    plot(g,layout=xy,rescale=FALSE,xlim=c(-1.3,1.3),ylim=c(-1.3,1.3),asp=1,
      vertex.size=vertex_size(d),vertex.size.scaling=FALSE,vertex.color=unname(colors[nodes$main_role_cameo]),
      vertex.frame.color='white',vertex.frame.width=.4,edge.color=adjustcolor('#59636D',alpha.f=if(scale=='report').14 else .32),
      edge.width=if(scale=='report').45 else .60,vertex.label=NA,vertex.label.dist=0,margin=0)
    viewports[[scale]]<-record_viewport(scale)
    for(j in seq_along(labelled))draw_callout(xy[labelled[j],],label_xy[j,],labs[labelled[j]])
    if(scale=='report'){
      ban<-which(nodes$actor_id=='A_d23122da-53ed-4374-af08-870aa2d7f8b0')
      stopifnot(length(ban)==1L,d[ban]==0)
      if(include_b)draw_callout(xy[ban,],xy[ban,]*1.14,'B',cex=.80)
    }
    title(main=sprintf('(%s) %s%s',letters[i],tools::toTitleCase(scale),if(scale=='paragraph')' (primary)' else ''),
      font.main=1,cex.main=.97,line=1.0)
    mtext(sprintf('%d ties; %d %s',ecount(g),sum(d==0),if(sum(d==0)==1)'isolate' else 'isolates'),side=3,line=.0,cex=.82)
  }
  par(mar=c(.15,.3,2.5,.3),family='sans',xaxs='i',yaxs='i');plot.new()
  plot.window(xlim=c(-1.3,1.3),ylim=c(-1.3,1.3),asp=1)
  viewports[['shared_key']]<-record_viewport('shared_key')
  title(main='Shared key',font.main=1,cex.main=.97,line=1.0)
  mtext('117 actors in each panel',side=3,line=.0,cex=.82)
  counts<-as.integer(table(factor(nodes$main_role_cameo,levels=roles)))
  legend(x=0,y=1.18,xjust=.5,yjust=1,legend=paste0(roles,' (',counts,')'),col=colors,
    pch=19,ncol=2,bty='n',cex=.93,pt.cex=1.05,x.intersp=.55,y.intersp=1.06)
  text(0,-.59,'Degree (same size scale)',cex=.88)
  key_x<-c(-.65,0,.65);key_degree<-c(0,20,60)
  symbols(key_x,rep(-.80,3),circles=vertex_size(key_degree)/200,inches=FALSE,add=TRUE,bg='#7B8792',fg='white',lwd=.4)
  text(key_x,rep(-.99,3),key_degree,cex=.85)
  original_legend<-'1–5: Table 1    B: Ban Ki-moon'
  if(include_b)text(0,-1.21,original_legend,cex=.79) else {
    # Preserve the surviving 1–5 legend's original position instead of centering it anew.
    # Cairo's vertical justification changes one device pixel when this shorter
    # string is measured. Compensate exactly to retain the original prefix ink.
    prefix_y<--1.21+diff(par('usr')[3:4])/(par('pin')[2]*300)
    text(-strwidth(original_legend,cex=.79)/2,prefix_y,'1–5: Table 1',adj=c(0,.5),cex=.79)
  }
  dev.off()
  viewports<-do.call(rbind,viewports)
  stopifnot(isTRUE(all.equal(viewports,read(file.path(fig,'network_viewports.csv')),tolerance=1e-12,check.attributes=FALSE)))
  invisible(viewports)
}

render(file.path(work,'figure_1_actor_network.png'),FALSE)
after<-setNames(vapply(bound_paths,hash,character(1)),basename(bound_paths));stopifnot(identical(before,after))
expected_hash<-'dd27e4a72bd87db5269ef648361940c5590433e39c682ce4e619888ceed80ed8'
actual_hash<-hash(file.path(work,'figure_1_actor_network.png'))
write_json(list(status='PASS',input_manifest_sha256=hash(manifest_path),source_sha256=hash(script),input_hashes=as.list(before),inputs_unchanged=TRUE,
  layout='Exact released coordinates and label positions; graph definitions and sizes unchanged',output_sha256=actual_hash,reference_png_sha256=expected_hash,
  byte_identical_to_release=identical(actual_hash,expected_hash),display_keys=as.list(setNames(nodes$name[labelled],labs[labelled])),
  rendering_note='Pixel identity depends on the original R/igraph/Cairo/font platform. Coordinates, graph topology, colours, sizes and viewports are asserted separately.'),
  file.path(work,'figure_verification.json'),pretty=TRUE,auto_unbox=TRUE,digits=15)
message('Figure1 rendered without changing released files. Exact PNG match: ',identical(actual_hash,expected_hash))
