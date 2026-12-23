/* Combine reviewed model pages without modifying either source project. */
(function(root){
  function mergeModelPage(project,incoming){
    if(!Array.isArray(project.model_analyzed_pages)||!Array.isArray(incoming.model_analyzed_pages)||incoming.model_analyzed_pages.length!==1)throw Error('Projeto de modelo inválido.');
    const page=incoming.model_analyzed_pages[0];
    if(project.model_analyzed_pages.includes(page))throw Error('Essa página já foi adicionada ao projeto.');
    if(!Array.isArray(project.pages)||!Array.isArray(incoming.pages)||project.pages.length!==incoming.pages.length||project.pages.some((p,i)=>p.number!==incoming.pages[i].number||p.image!==incoming.pages[i].image))throw Error('As páginas não pertencem ao mesmo documento.');
    if(!Array.isArray(project.measures)||!Array.isArray(incoming.measures)||!incoming.measures.length||incoming.measures.some(m=>m.page!==page))throw Error('O resultado da página não contém compassos válidos.');
    const measures=[...project.measures,...incoming.measures].sort((a,b)=>(a.page||0)-(b.page||0)||(a.system||0)-(b.system||0)).map((m,i)=>({...m,number:String(i+1)}));
    const merged={...project,measures,model_analyzed_pages:[...project.model_analyzed_pages,page].sort((a,b)=>a-b),warnings:[...new Set([...(project.warnings||[]),...(incoming.warnings||[])])]};
    if(merged.capo_suggestion===undefined&&incoming.capo_suggestion!==undefined)merged.capo_suggestion=incoming.capo_suggestion;
    return merged;
  }
  if(typeof module!=='undefined'&&module.exports)module.exports={mergeModelPage};
  else root.mergeModelPage=mergeModelPage;
})(typeof globalThis!=='undefined'?globalThis:this);
