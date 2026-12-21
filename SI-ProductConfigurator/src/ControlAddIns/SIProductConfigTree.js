let siProductConfigTreeBranches = [];
let siTreeCleanup=null, siDetailsHost=null, siDetailsVisible=true, siDetailsData={}, siSearch='', siSelectedNo='';
const siSectionStates=new Map();
function ToggleDetails(){siDetailsVisible=!siDetailsVisible;if(siDetailsHost)siDetailsHost.hidden=!siDetailsVisible;}
function RenderDetails(json){siDetailsData=JSON.parse(json||'{}');siSelectedNo=siDetailsData.configNo||'';drawDetails();}
function drawDetails(){
    if(!siDetailsHost)return;
    siDetailsHost.replaceChildren();
    const h=document.createElement('h2');h.textContent='Деталі конфігурації';siDetailsHost.append(h);
    const title=document.createElement('div');title.textContent=siDetailsData.title||'Виберіть конфігурацію в дереві.';siDetailsHost.append(title);
    for(const section of siDetailsData.sections||[]){
        const block=document.createElement('details');block.open=siSectionStates.get(section.caption)!==false;
        const summary=document.createElement('summary');summary.textContent=section.caption;block.append(summary);
        block.ontoggle=()=>siSectionStates.set(section.caption,block.open);
        for(const r of section.rows||[]){const line=document.createElement('div');line.className='si-config-detail-row';const key=document.createElement('span');key.textContent=r.caption;const value=document.createElement('strong');value.textContent=(r.value||'—')+(r.unit?' '+r.unit:'');line.append(key,value);block.append(line);}
        if(section.caption==='ERP-проєкція'){
            for(const [code,caption,command] of [[siDetailsData.itemNo,'Відкрити товар','openitem'],[siDetailsData.variantCode,'Відкрити варіант','openvariant']]){
                if(!code)continue;const button=document.createElement('button');button.textContent=caption;button.style.margin='8px 8px 0 0';button.onclick=()=>Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeCommand',[command,siDetailsData.configNo]);block.append(button);
            }
        }
        siDetailsHost.append(block);
    }
}


function ExpandAll() {
    siProductConfigTreeBranches.forEach(branch => {
        branch.kids.style.display = 'block';
        branch.toggle.textContent = '▼';
    });
}

function CollapseAll() {
    siProductConfigTreeBranches.forEach(branch => {
        branch.kids.style.display = 'none';
        branch.toggle.textContent = '▶';
    });
}

function sortConfigurationTreeAlphabetically(nodes) {
    if (!Array.isArray(nodes)) {
        return [];
    }

    nodes.sort((a, b) =>
        (a.name || '').localeCompare(
            (b.name || ''),
            'uk-UA',
            { sensitivity: 'base', numeric: true }
        )
    );

    nodes.forEach(node => {
        if (Array.isArray(node.children) && node.children.length > 0) {
            sortConfigurationTreeAlphabetically(node.children);
        }
    });

    return nodes;
}

function RenderTree(treeJson) {
    const data = sortConfigurationTreeAlphabetically(JSON.parse(treeJson || '[]'));
    const root = document.getElementById('controlAddIn');
    if (siTreeCleanup) siTreeCleanup();
    root.replaceChildren();
    if (!document.getElementById('si-config-style')) {
        const style = document.createElement('style');
        style.id = 'si-config-style';
        style.textContent = `
            html,body,#controlAddIn {height:100%;margin:0;min-height:0;overflow:hidden;}
            #controlAddIn {font:14px 'Segoe UI',sans-serif;color:#323130;box-sizing:border-box;}
            .si-config-workspace {display:flex;height:100%;min-height:0;gap:8px;box-sizing:border-box;}
            .si-config-tree {flex:1;min-width:0;min-height:0;display:flex;flex-direction:column;border:1px solid #ddd;overflow:hidden;}
            .si-config-details {flex:0 0 34%;min-width:0;overflow:auto;border:1px solid #ddd;padding:12px;box-sizing:border-box;}
            .si-config-details[hidden] {display:none;}
            .si-config-scroll {flex:1;min-height:0;overflow:auto;}
            .si-config-grid {display:grid;grid-template-columns:minmax(220px,2fr) minmax(145px,1fr) minmax(145px,1fr);min-width:510px;box-sizing:border-box;}
            .si-config-search {display:flex;gap:8px;padding:8px;background:#fafafa;}
            .si-config-search input {flex:1;min-width:0;font:inherit;padding:5px;}
            .si-config-details h2 {font-size:16px;margin:0 0 12px;overflow-wrap:anywhere;}
            .si-config-details details {margin:12px 0;}
            .si-config-details summary {font-weight:600;cursor:pointer;border-bottom:1px solid #ddd;padding:6px 0;}
            .si-config-detail-row {display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:10px;padding:6px 0;border-bottom:1px solid #eee;overflow-wrap:anywhere;}
            .si-config-detail-row strong {text-align:right;font-weight:600;}
            @media(max-width:760px) {.si-config-workspace {flex-direction:column;} .si-config-details {flex:0 0 42%;}}
        `;
        document.head.appendChild(style);
    }
    const workspace = document.createElement('div'); workspace.className='si-config-workspace';
    const panel = document.createElement('div'); panel.className='si-config-tree';
    const searchBar = document.createElement('div'); searchBar.className='si-config-search';
    const search = document.createElement('input'); search.type='search'; search.placeholder='Пошук конфігурацій'; search.value=siSearch; search.setAttribute('aria-label','Пошук конфігурацій');
    const clear = document.createElement('button'); clear.textContent='Очистити'; clear.onclick=()=>{search.value='';search.dispatchEvent(new Event('input'));};
    searchBar.append(search,clear); panel.append(searchBar);
    const scroll = document.createElement('div'); scroll.className='si-config-scroll';
    const header = document.createElement('div'); header.className='si-config-grid';
    Object.assign(header.style,{fontWeight:'600',padding:'8px',borderBottom:'1px solid #d2d2d2',background:'#fafafa',position:'sticky',top:'0',zIndex:'1'});
    ['Назва конфігурації','Статус','Готовність проєкції'].forEach(t=>{const c=document.createElement('div');c.textContent=t;header.append(c);});
    const body = document.createElement('div');
    scroll.append(header,body);panel.append(scroll);
    const details = document.createElement('aside'); details.className='si-config-details';details.hidden=!siDetailsVisible;
    workspace.append(panel,details);root.append(workspace);siDetailsHost=details;drawDetails();

    let selectedRow = null;
    const branchNodes = [];
    siProductConfigTreeBranches = branchNodes;
    let contextMenu = null;

    function closeContextMenu() {
        if (contextMenu && contextMenu.parentNode) contextMenu.parentNode.removeChild(contextMenu);
        contextMenu = null;
    }

    // Dismiss the context menu without requiring a command selection.
    // `blur` is essential in BC because a click elsewhere on the page moves
    // focus outside the Control Add-In iframe/document.
    const dismiss=e=>{if(contextMenu&&!contextMenu.contains(e.target))closeContextMenu();};
    const escape=e=>{if(e.key==='Escape')closeContextMenu();};
    document.addEventListener('pointerdown',dismiss);window.addEventListener('blur',closeContextMenu);window.addEventListener('keydown',escape);
    siTreeCleanup=()=>{closeContextMenu();document.removeEventListener('pointerdown',dismiss);window.removeEventListener('blur',closeContextMenu);window.removeEventListener('keydown',escape);};

    function addContextCommand(menu, caption, enabled, handler) {
        const item = document.createElement('div');
        item.textContent = caption;
        item.style.padding = '7px 24px 7px 12px';
        item.style.whiteSpace = 'nowrap';
        item.style.userSelect = 'none';
        item.style.color = enabled ? '#323130' : '#a19f9d';
        item.style.cursor = enabled ? 'pointer' : 'default';
        if (enabled) {
            item.onmouseenter = () => item.style.background = '#f3f2f1';
            item.onmouseleave = () => item.style.background = '';
            item.onclick = (e) => {
                e.stopPropagation();
                closeContextMenu();
                handler();
            };
        }
        menu.appendChild(item);
    }

    function showContextMenu(e, node, row) {
        e.preventDefault();
        e.stopPropagation();
        closeContextMenu();

        if (!node.configNo) return;

        if (selectedRow) {
            selectedRow.style.background = '';
            selectedRow.style.borderLeft = '';
        }
        selectedRow = row;
        row.style.background = '#e5f3f8';
        row.style.borderLeft = '3px solid #008575';
        siSelectedNo=node.configNo||'';
        Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeSelected', [node.type, node.configNo]);

        const menu = document.createElement('div');
        contextMenu = menu;
        menu.style.position = 'fixed';
        menu.style.left = e.clientX + 'px';
        menu.style.top = e.clientY + 'px';
        menu.style.zIndex = '2147483647';
        menu.style.minWidth = '170px';
        menu.style.background = '#ffffff';
        menu.style.border = '1px solid #c8c6c4';
        menu.style.boxShadow = '0 4px 12px rgba(0,0,0,.18)';
        menu.style.padding = '4px 0';
        menu.style.fontFamily = 'Segoe UI, sans-serif';
        menu.style.fontSize = '14px';

        addContextCommand(menu, 'Переглянути', true, () =>
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeCommand', ['view', node.configNo])
        );
        addContextCommand(menu, 'Видалити', node.canDeleteProjection === true, () =>
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeCommand', ['delete', node.configNo])
        );

        document.body.appendChild(menu);

        const rect = menu.getBoundingClientRect();
        if (rect.right > window.innerWidth)
            menu.style.left = Math.max(0, window.innerWidth - rect.width - 4) + 'px';
        if (rect.bottom > window.innerHeight)
            menu.style.top = Math.max(0, window.innerHeight - rect.height - 4) + 'px';
    }


    function cell(text) {
        const c=document.createElement('div'); c.textContent=text || ''; c.style.paddingRight='10px'; c.style.overflow='hidden'; c.style.textOverflow='ellipsis'; c.style.whiteSpace='nowrap'; return c;
    }

    function makeNode(node, level) {
        const wrap=document.createElement('div');
        const row=document.createElement('div');
        row.className='si-config-grid';
        row.style.minHeight='32px'; row.style.alignItems='center'; row.style.borderBottom='1px solid #edebe9'; row.style.cursor='pointer'; row.style.padding='0 8px';

        const name=document.createElement('div'); name.style.display='flex'; name.style.alignItems='center'; name.style.minWidth='0'; name.style.paddingLeft=(level*28)+'px';
        const hasChildren=node.children && node.children.length>0;
        const toggle=document.createElement('span'); toggle.style.width='20px'; toggle.style.flex='0 0 20px'; toggle.style.textAlign='center'; toggle.textContent=hasChildren?'▼':(node.type==='family'?'•':''); name.appendChild(toggle);
        const icon=document.createElement('span'); icon.style.width='22px'; icon.style.flex='0 0 22px'; icon.style.textAlign='center'; icon.style.marginRight='5px';
        icon.textContent=node.type==='family'?'▾':(node.type==='item'?'▣':'◆');
        icon.title=node.type==='family'?'Сімейство':(node.type==='item'?'Конфігурація товару':'Конфігурація варіанта'); name.appendChild(icon);
        const label=document.createElement('span'); label.textContent=node.name || ''; label.style.overflow='hidden'; label.style.textOverflow='ellipsis'; label.style.whiteSpace='nowrap';
        if(node.type==='family') label.style.fontWeight='700'; else if(node.type==='item') label.style.fontWeight='600';

        // Configuration nodes behave like links, consistent with ItemCustomView:
        // clicking the name opens the configuration card, while clicking elsewhere
        // on the row only selects the node.
        if(node.configNo) {
            label.style.color='#007e87';
            label.style.cursor='pointer';
            label.style.textDecoration='none';
            label.title='Відкрити картку конфігурації: ' + (node.name || node.configNo || '');
            label.tabIndex=0;
            label.setAttribute('role','link');

            const openConfigurationCard=(e)=>{
                e.stopPropagation();
                if(selectedRow){selectedRow.style.background='';selectedRow.style.borderLeft='';}
                selectedRow=row;
                row.style.background='#e5f3f8';
                row.style.borderLeft='3px solid #008575'; siSelectedNo=node.configNo||'';
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeSelected',[node.type,node.configNo]);
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeOpen',[node.configNo]);
            };

            label.onclick=openConfigurationCard;
            label.onmouseenter=()=>{label.style.textDecoration='underline';};
            label.onmouseleave=()=>{label.style.textDecoration='none';};
            label.onfocus=()=>{label.style.outline='1px dotted #605e5c';label.style.outlineOffset='2px';};
            label.onblur=()=>{label.style.outline='';label.style.outlineOffset='';};
            label.onkeydown=(e)=>{
                if(e.key==='Enter' || e.key===' ') {
                    e.preventDefault();
                    openConfigurationCard(e);
                }
            };
        }

        name.appendChild(label); row.appendChild(name);
        row.appendChild(cell(node.status)); row.appendChild(cell(node.readinessStatus));

        const kids=document.createElement('div'); kids.style.display='block';
        if(hasChildren) node.children.forEach(ch => kids.appendChild(makeNode(ch, level+1)));
        if(hasChildren) branchNodes.push({toggle:toggle,kids:kids});

        row.onmouseenter=()=>{ if(selectedRow!==row) row.style.background='#f3f2f1'; };
        row.onmouseleave=()=>{ if(selectedRow!==row) row.style.background=''; };
        row.onclick=(e)=>{
            e.stopPropagation();
            if(selectedRow){selectedRow.style.background='';selectedRow.style.borderLeft='';}
            selectedRow=row; row.style.background='#e5f3f8'; row.style.borderLeft='3px solid #008575'; siSelectedNo=node.configNo||'';
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeSelected',[node.type,node.configNo || '']);
            if(hasChildren && e.target===toggle) { const open=kids.style.display==='none'; kids.style.display=open?'block':'none'; toggle.textContent=open?'▼':'▶'; }
        };
        row.ondblclick=(e)=>{e.stopPropagation(); if(node.configNo) Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('NodeOpen',[node.configNo]);};
        row.oncontextmenu=(e)=>showContextMenu(e,node,row);
        toggle.onclick=(e)=>{e.stopPropagation(); if(!hasChildren)return; const open=kids.style.display==='none'; kids.style.display=open?'block':'none'; toggle.textContent=open?'▼':'▶';};

        if(node.configNo && node.configNo===siSelectedNo){selectedRow=row;row.style.background='#e5f3f8';row.style.borderLeft='3px solid #008575';}
        wrap.appendChild(row); wrap.appendChild(kids); return wrap;
    }
    function filter(nodes, terms, inherited=false){
        return nodes.flatMap(n=>{
            const match=inherited||terms.every(t=>([n.name,n.configNo,n.status,n.readinessStatus].join(' ').toLocaleLowerCase('uk-UA')).includes(t));
            const children=filter(n.children||[],terms,match);
            return match||children.length?[{...n,children}]:[];
        });
    }
    function draw(){body.replaceChildren();branchNodes.length=0;selectedRow=null;const terms=siSearch.toLocaleLowerCase('uk-UA').trim().split(/\s+/).filter(Boolean);filter(data,terms).forEach(n=>body.appendChild(makeNode(n,0)));}
    search.oninput=()=>{siSearch=search.value;draw();};draw();
}
