let siWorkspaceTree, siWorkspaceDetails;
let cwNodes = [], cwSearch, cwStatus, cwReadiness, cwSelectedNo = '';
const cwCollapsed = new Set();
function cwInvoke(method, args) { Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(method, args); }
function cwLink(label, callback) {
    const link = document.createElement('button'); link.type = 'button'; link.className = 'cw-link';
    link.textContent = label; link.onclick = e => { e.stopPropagation(); callback(); }; return link;
}
let cwSelectedRow = null, cwRequestId = 0;
const cwSectionStates = new Map();
function cwSelect(row, node) {
    if (cwSelectedRow) cwSelectedRow.classList.remove('cw-selected');
    cwSelectedRow = row;
    cwSelectedNo = node.configNo || '';
    row.classList.add('cw-selected');
    const requestId = ++cwRequestId;
    siWorkspaceDetails.textContent = node.configNo ? 'Завантаження деталей…' : 'Виберіть конфігурацію в цьому сімействі.';
    siWorkspaceDetails.scrollTop = 0;
    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeSelected', [node.configNo || '', requestId]);
}
function RenderDetails(json) {
    if (!siWorkspaceDetails) return;
    let data;
    try { data = JSON.parse(json); } catch (e) { return; }
    if (data.requestId !== cwRequestId || !cwSelectedNo) return;
    siWorkspaceDetails.replaceChildren();
    const title = document.createElement('div');
    title.className = 'cw-detail-title';
    title.textContent = data.title || 'Конфігурацію не знайдено.';
    siWorkspaceDetails.append(title);
    for (const section of data.sections || []) {
        const block = document.createElement('details');
        block.open = cwSectionStates.get(section.caption) !== false;
        block.addEventListener('toggle', () => cwSectionStates.set(section.caption, block.open));
        const summary = document.createElement('summary');
        summary.textContent = section.caption;
        block.append(summary);
        for (const r of section.rows || []) {
            const line = document.createElement('div'); line.className = 'cw-detail-row';
            const key = document.createElement('span'); key.textContent = r.caption;
            const value = document.createElement('span');
            const v = String(r.value ?? ''); const u = String(r.unit ?? '');
            value.textContent = v ? v + (u && !v.toUpperCase().endsWith(' ' + u.toUpperCase()) && v.toUpperCase() !== u.toUpperCase() ? ' ' + u : '') : '—';
            const target = section.caption === 'ERP-проєкція' && v ?
                ((r.caption === 'Код товару' || r.caption === 'Товар') && data.itemNo ? 'item' :
                (r.caption === 'Код варіанта' || r.caption === 'Варіант') && data.variantCode ? 'variant' : '') : '';
            if (target) value.replaceChildren(cwLink(value.textContent, () => cwInvoke('ProjectionOpen', [data.configNo, target])));
            line.append(key, value); block.append(line);
        }
        if (!(section.rows || []).length) {
            const empty = document.createElement('div'); empty.textContent = 'Немає даних.'; block.append(empty);
        }
        siWorkspaceDetails.append(block);
    }
}
function siConfigWorkspaceInitialize() {
    const host = document.getElementById('controlAddIn');
    if (!host) throw new Error('Missing controlAddIn host');
    const style = document.createElement('style');
    style.textContent = `
        html,body {height:100%;margin:0;overflow:hidden;}
        #controlAddIn {height:100%;min-height:0;overflow:hidden;font:14px 'Segoe UI',sans-serif;color:#323130;}
        .cw-shell {display:flex;height:100%;width:100%;min-height:0;overflow:hidden;gap:8px;box-sizing:border-box;}
        .cw-tree,.cw-details {border:1px solid #d2d2d2;box-sizing:border-box;min-width:0;min-height:0;overflow:hidden;display:flex;flex-direction:column;}
        .cw-tree {flex: 2 1 0;} .cw-details {flex:1 1 0;}
        .cw-heading {padding:10px;font-weight:600;background:#fafafa;border-bottom:1px solid #ddd;flex:none;}
        .cw-scroll {flex:1 1 0;min-height:0;overflow:auto;}
        .cw-grid {display:grid;grid-template-columns:minmax(240px,2fr) minmax(155px,1fr) minmax(155px,1fr);align-items:center;min-width:550px;box-sizing:border-box;}
        .cw-header {position:sticky;top:0;background:#fafafa;z-index:1;font-weight:600;border-bottom:1px solid #ccc;}
        .cw-row {min-height:30px;border-bottom:1px solid #eee;}
        .cw-cell {padding:5px 8px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}
        .cw-toggle {display:inline-block;width:20px;border:0;background:none;color:inherit;padding:0;cursor:pointer;}
        .cw-details-body {padding:12px;line-height:1.6;}
        .cw-tools {display:flex;flex-wrap:wrap;gap:5px;padding:6px;flex:none;border-bottom:1px solid #ddd;}
        .cw-tools input,.cw-tools select,.cw-tools button {font:inherit;min-width:0;padding:4px;}
        .cw-tools input {flex:1 1 160px;}
        .cw-tools .cw-clear-filter {min-width:130px;padding-inline:12px;white-space:nowrap;}
        .cw-link {font:inherit;color:#008795;background:none;border:0;padding:0;text-align:inherit;cursor:pointer;}
        .cw-link:hover {text-decoration:underline;}
        .cw-row {cursor:pointer;}
        .cw-row.cw-selected {background:#dceff2;box-shadow:inset 2px 0 #008795;}
        .cw-detail-title {font-weight:600;color:#008795;overflow-wrap:anywhere;}
        .cw-details-body details {margin:12px 0;}
        .cw-details-body summary {font-weight:600;cursor:pointer;border-bottom:1px solid #ddd;padding:4px 0;}
        .cw-detail-row {display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:10px;padding:5px 0;border-bottom:1px solid #eee;overflow-wrap:anywhere;}
        .cw-detail-row span:last-child {text-align:right;}
    `;
    document.head.append(style);
    const shell = document.createElement('div'); shell.className='cw-shell';
    const left=document.createElement('section'); left.className='cw-tree';
    const right=document.createElement('aside'); right.className='cw-details';
    function heading(text){const el=document.createElement('div');el.className='cw-heading';el.textContent=text;return el;}
    siWorkspaceTree=document.createElement('div');siWorkspaceTree.className='cw-scroll';
    siWorkspaceDetails=document.createElement('div');siWorkspaceDetails.className='cw-scroll cw-details-body';
    siWorkspaceDetails.textContent='Виберіть конфігурацію в дереві.';
    const tools = document.createElement('div'); tools.className = 'cw-tools';
    cwSearch = document.createElement('input'); cwSearch.placeholder = 'Пошук конфігурацій'; cwSearch.setAttribute('aria-label','Пошук конфігурацій');
    cwStatus = document.createElement('select'); cwStatus.setAttribute('aria-label','Статус');
    cwReadiness = document.createElement('select'); cwReadiness.setAttribute('aria-label','Готовність проєкції');
    cwSearch.oninput = cwStatus.onchange = cwReadiness.onchange = () => { cwCollapsed.clear(); cwDraw(); };
    function button(text, fn) { const b=document.createElement('button'); b.type='button'; b.textContent=text; b.onclick=fn; return b; }
    const clearFilter = button('Очистити фільтр',()=>{cwSearch.value=cwStatus.value=cwReadiness.value='';cwDraw();});
    clearFilter.className = 'cw-clear-filter';
    tools.append(cwSearch, cwStatus, cwReadiness, clearFilter);
    left.append(heading('Дерево конфігурацій'),tools,siWorkspaceTree);
    right.append(heading('Деталі конфігурації'),siWorkspaceDetails);
    shell.append(left,right);host.replaceChildren(shell);
    cwStartAutoRefresh();
}
function cwWalk(nodes, fn, prefix='') {
    for (const n of nodes) { const k=prefix+'/'+(n.configNo || n.name); fn(n,k); cwWalk(n.children || [],fn,k); }
}
function RenderTree(json) {
    if(!siWorkspaceTree)return;
    let nodes;try{nodes=JSON.parse(json);}catch(e){siWorkspaceTree.textContent='Помилка читання дерева';return;}
    if(!Array.isArray(nodes))return;
    cwNodes=nodes;
    for(const [select,field,title] of [[cwStatus,'status','Усі статуси'],[cwReadiness,'readinessStatus','Уся готовність']]) {
        const old=select.value, values=new Set(); cwWalk(nodes,n=>{if(n[field])values.add(n[field]);});
        select.replaceChildren(new Option(title,''));
        for(const v of [...values].sort((a,b)=>a.localeCompare(b,'uk-UA')))select.add(new Option(v,v));
        if(values.has(old))select.value=old;
    }
    cwDraw(true);
}
function cwDraw(refresh=false) {
    const collator=new Intl.Collator('uk-UA',{numeric:true,sensitivity:'base'});
    const words=cwSearch.value.toLocaleLowerCase('uk-UA').trim().split(/\s+/).filter(Boolean);
    function filter(list, prefix='', inherited='') {
        return list.flatMap(n=>{
            const k=prefix+'/'+(n.configNo || n.name);
            const path=(inherited+' '+(n.name||'')+' '+(n.configNo||'')).toLocaleLowerCase('uk-UA');
            const children=filter(n.children||[],k,path);
            const match=words.every(w=>path.includes(w)) && (!cwStatus.value || n.status===cwStatus.value) && (!cwReadiness.value || n.readinessStatus===cwReadiness.value);
            return match || children.length ? [{...n,children,key:k}] : [];
        });
    }
    const nodes=filter(cwNodes);
    cwCloseMenu();
    const scroll=siWorkspaceTree.scrollTop;
    function cell(value){const el=document.createElement('div');el.className='cw-cell';el.textContent=value||'';el.title=value||'';return el;}
    const header=document.createElement('div');header.className='cw-grid cw-header';
    header.append(cell('Назва конфігурації'),cell('Статус'),cell('Готовність проєкції'));
    siWorkspaceTree.replaceChildren(header); cwSelectedRow=null;
    let selectedNode=null;
    function render(list,parent,level){
        for(const node of [...list].sort((a,b)=>collator.compare(a.name||'',b.name||''))){
            const row=document.createElement('div');row.className='cw-grid cw-row';
            const name=cell('');name.style.paddingLeft=(8+level*22)+'px';name.title=node.name||'';
            const children=node.children;
            const branch=document.createElement('div');branch.hidden=cwCollapsed.has(node.key);
            const toggle=document.createElement('button');toggle.className='cw-toggle';toggle.textContent=children.length?(branch.hidden?'▶':'▼'):'·';toggle.disabled=!children.length;
            if(children.length){toggle.setAttribute('aria-expanded',String(!branch.hidden));toggle.onclick=(event)=>{event.stopPropagation();branch.hidden=!branch.hidden;if(branch.hidden)cwCollapsed.add(node.key);else cwCollapsed.delete(node.key);toggle.textContent=branch.hidden?'▶':'▼';toggle.setAttribute('aria-expanded',String(!branch.hidden));};}
            const label=node.configNo?cwLink(node.name||node.configNo,()=>{cwSelect(row,node);cwInvoke('NodeOpen',[node.configNo]);}):document.createElement('span');
            if(!node.configNo)label.textContent=node.name||'';if(node.type==='family')label.style.fontWeight='600';
            row.addEventListener('click',()=>cwSelect(row,node));
            if(node.configNo)row.addEventListener('contextmenu',e=>cwContextMenu(e,row,node));
            name.append(toggle,label);row.append(name,cell(node.status),cell(node.readinessStatus));parent.append(row,branch);
            if(cwSelectedNo && node.configNo===cwSelectedNo){cwSelectedRow=row;selectedNode=node;row.classList.add('cw-selected');}
            if(children.length)render(children,branch,level+1);
        }
    }
    render(nodes,siWorkspaceTree,0);
    if(!nodes.length){const empty=cell('Нічого не знайдено.');siWorkspaceTree.append(empty);}
    if(!selectedNode){const hadSelection=!!cwSelectedNo;cwSelectedNo='';++cwRequestId;siWorkspaceDetails.textContent='Виберіть конфігурацію в дереві.';if(hadSelection)cwInvoke('NodeSelected',['',cwRequestId]);}
    else if(refresh)cwSelect(cwSelectedRow,selectedNode);
    siWorkspaceTree.scrollTop=scroll;
}

let cwMenu;
function cwCloseMenu(){if(cwMenu){cwMenu.remove();cwMenu=null;}}
function cwContextMenu(e,row,node){
    e.preventDefault();e.stopPropagation();cwCloseMenu();cwSelect(row,node);
    const menu=document.createElement('div');cwMenu=menu;
    Object.assign(menu.style,{position:'fixed',zIndex:'2147483647',background:'#fff',border:'1px solid #c8c6c4',boxShadow:'0 4px 12px rgba(0,0,0,.18)',padding:'4px',font:'14px Segoe UI, sans-serif'});
    for(const [label,command,enabled] of [['Переглянути','view',true],['Видалити','delete',node.canDeleteProjection===true]]){
        const b=document.createElement('button');b.type='button';b.textContent=label;b.disabled=!enabled;
        Object.assign(b.style,{display:'block',width:'100%',textAlign:'left',padding:'6px 12px'});
        b.onclick=()=>{cwCloseMenu();cwInvoke('NodeCommand',[command,node.configNo]);};menu.append(b);
    }
    document.body.append(menu);const r=menu.getBoundingClientRect();
    menu.style.left=Math.max(0,Math.min(e.clientX,innerWidth-r.width))+'px';menu.style.top=Math.max(0,Math.min(e.clientY,innerHeight-r.height))+'px';
}
document.addEventListener('pointerdown',e=>{if(cwMenu&&!cwMenu.contains(e.target))cwCloseMenu();});
document.addEventListener('keydown',e=>{if(e.key==='Escape')cwCloseMenu();});
window.addEventListener('resize',cwCloseMenu);
function ToggleDetails(){const panel=document.querySelector('.cw-details');if(panel)panel.style.display=panel.style.display==='none'?'':'none';}
function ExpandAll(){cwCollapsed.clear();cwDraw();}
function CollapseAll(){cwWalk(cwNodes,(n,k)=>{if(n.children?.length)cwCollapsed.add(k);});cwDraw();}

// Refresh only through the supported control-add-in bridge; no host DOM access.
let cwRefreshTimer, cwRefreshPending = false;
function cwRequestRefresh() {
    if (document.hidden || cwRefreshPending || !siWorkspaceTree || !siWorkspaceTree.isConnected) return;
    cwRefreshPending = true;
    const release = () => { cwRefreshPending = false; };
    try {
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('RefreshRequested', [], false, release, release);
    } catch (error) { release(); console.error('Workspace refresh failed:', error); }
}
function cwStartAutoRefresh() {
    if (cwRefreshTimer) return;
    cwRefreshTimer = window.setInterval(cwRequestRefresh, 10000);
    document.addEventListener('visibilitychange', cwRequestRefresh);
    window.addEventListener('focus', cwRequestRefresh);
    window.addEventListener('pagehide', () => {
        window.clearInterval(cwRefreshTimer); cwRefreshTimer = undefined;
    });
    window.addEventListener('pageshow', cwStartAutoRefresh);
}
