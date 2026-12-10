
(function(){
  var input=document.getElementById('q'), box=document.getElementById('res');
  var data=window.SEARCH_INDEX||[], sel=-1;
  // Folder holding the documentation pages, derived from any nav link:
  // data-open is the absolute path of that link's target, href is relative to
  // this page, so normalising data-open minus href leaves the page's folder.
  var docDir=(document.body.getAttribute('data-docroot')||'')+'/';

  function norm(s){return (s||'').toLowerCase();}
  function render(list){
    box.innerHTML='';
    list.slice(0,12).forEach(function(it,i){
      var base=(location.pathname.indexOf('/classes/')>=0)?'../':''; var a=document.createElement('a'); a.href=base+it.href;
      // absolute drive path, so the sandboxed preview can open it via rool.openFile
      if(docDir){try{a.setAttribute('data-open',new URL('file://'+docDir+it.href).pathname);}catch(err){}}
      a.innerHTML='<span>'+it.title+'</span><small>'+it.kind+' &middot; '+it.ctx+'</small>';
      box.appendChild(a);
    });
    box.style.display=list.length?'block':'none'; sel=-1;
  }
  function search(){
    var q=norm(input.value.trim()); if(!q){box.style.display='none';return;}
    var hits=data.map(function(it){
      var s=norm(it.text), score=0;
      if(norm(it.title).indexOf(q)>=0) score+=100;
      if(norm(it.kind).indexOf(q)>=0) score+=30;
      if(s.indexOf(q)>=0) score+=20;
      return {it:it,score:score};
    }).filter(function(x){return x.score>0;}).sort(function(a,b){return b.score-a.score;}).map(function(x){return x.it;});
    render(hits);
  }
  input.addEventListener('input',search);
  input.addEventListener('keydown',function(e){
    var as=box.querySelectorAll('a');
    if(e.key==='ArrowDown'){e.preventDefault();sel=Math.min(sel+1,as.length-1);}
    else if(e.key==='ArrowUp'){e.preventDefault();sel=Math.max(sel-1,0);}
    else if(e.key==='Enter'&&as[sel]){window.location=as[sel].href;}
    else if(e.key==='Escape'){box.style.display='none';}
    as.forEach(function(a,i){a.className=(i===sel)?'sel':'';});
  });
  document.addEventListener('click',function(e){ if(!e.target.closest('.search')) box.style.display='none'; });
  document.addEventListener('keydown',function(e){ if((e.ctrlKey||e.metaKey)&&e.key==='k'){e.preventDefault();input.focus();} });
  Array.prototype.forEach.call(document.querySelectorAll('nav .grp>button'),function(b){
    b.addEventListener('click',function(){ b.parentNode.classList.toggle('closed'); });
  });
  var cur=document.body.getAttribute('data-page');
  Array.prototype.forEach.call(document.querySelectorAll('nav a'),function(a){
    if(a.getAttribute('href')===cur){a.className='on';
      var g=a.closest('.grp'); if(g){g.classList.remove('closed');} }
  });
})();
