function siConfigWizardV2Initialize() {
    const host = document.getElementById('controlAddIn');
    if (!host) throw new Error('Missing controlAddIn host');
    const style = document.createElement('style');
    style.textContent = `
    html,body{height:100%;margin:0;overflow:hidden;color-scheme:light;}
    #controlAddIn{height:100%;min-height:0;overflow:hidden;font:14px 'Segoe UI',sans-serif;color:#242424;background:#ffffff;}
    .wv2{height:100%;min-height:0;display:flex;flex-direction:column;box-sizing:border-box;padding:8px 16px;gap:12px;--line:#d1d1d1;--accent:#008795;}
    .wv2 *{box-sizing:border-box;}
    .wv2 h2,.wv2 h3,.wv2 p{margin:0;}.wv2 h2{font-size:20px;}.wv2 h3{font-size:16px;}
    .wv2-header,.wv2-context,.wv2-preview,.wv2-footer{flex:none;}
    .wv2-header{display:grid;gap:10px;border-bottom:1px solid var(--line);padding-bottom:12px;}
    .wv2-steps{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px;font-size:13px;}
    .wv2-step{padding:9px;border-radius:5px;}.wv2-current{color:var(--accent);background:color-mix(in srgb,var(--accent) 10%,transparent);font-weight:600;}.wv2-done{color:var(--accent);}
    .wv2-context{display:grid;gap:10px;}.wv2-fields{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px;}.wv2-field{display:grid;gap:5px;min-width:0;}
    .wv2-value{min-height:36px;padding:8px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}.wv2-lookup{border:1px solid var(--line);border-radius:5px;display:flex;justify-content:space-between;gap:8px;}
    .wv2-toggles{display:flex;flex-wrap:wrap;gap:8px 16px;font-size:12px;}.wv2-toggle{display:flex;align-items:center;gap:5px;}.wv2-switch{width:32px;height:18px;border:1px solid var(--line);border-radius:12px;position:relative;display:inline-block;}.wv2-toggle input{margin:0;}.wv2-toggle:has(input:disabled){opacity:.65;}.wv2-switch:after{content:'';position:absolute;left:2px;top:2px;width:12px;height:12px;border-radius:50%;background:#616161;}.wv2-on{background:#008795;}.wv2-on:after{left:16px;background:white;}
    .wv2-tablebox{flex:1 1 0;min-height:0;display:flex;flex-direction:column;border:1px solid var(--line);border-radius:5px;overflow:hidden;}.wv2-tablehead{flex:none;display:flex;align-items:center;justify-content:space-between;padding:10px;gap:8px;}.wv2-scroll{flex:1 1 0;min-height:0;overflow:auto;}.wv2 table{width:100%;border-collapse:separate;border-spacing:0;table-layout:fixed;min-width:430px;font-size:13px;}.wv2 th,.wv2 td{text-align:left;padding:7px 8px;border-bottom:1px solid var(--line);overflow-wrap:anywhere;}.wv2 th{position:sticky;top:0;background:#ffffff;z-index:1;font-size:12px;}.wv2 td:nth-child(3),.wv2-link{color:var(--accent);}.wv2-add{padding:8px;}.wv2 td.wv2-actions{text-align:right;white-space:nowrap;}.wv2-actions button{padding:6px 10px;}
    .wv2-preview{padding:8px 12px;display:grid;gap:6px;}.wv2-name{color:var(--accent);font-size:17px;font-weight:600;}.wv2-footer{border-top:1px solid var(--line);padding-top:10px;display:flex;justify-content:flex-end;gap:8px;}.wv2 button{font:inherit;padding:8px 14px;border:1px solid var(--line);border-radius:5px;background:#ffffff;color:#242424;}.wv2 button.wv2-primary{background:#008795;color:white;}.wv2 button:disabled{cursor:default;}.wv2-note{font-size:11px;color:#616161;}
    .wv2 input{font:inherit;color:#242424;background:#ffffff;border:1px solid #8a8886;border-radius:2px;accent-color:#008795;}.wv2 button:not(:disabled):hover{border-color:#008795;background:#eaf6f6;}.wv2 button.wv2-primary:not(:disabled):hover{background:#006f79;}.wv2 button:disabled{color:#767676;background:#f5f5f5;}.wv2 button:focus-visible,.wv2 input:focus-visible{outline:2px solid #008795;outline-offset:1px;}
    @media(max-height:520px){.wv2{gap:6px;padding:4px 8px;}.wv2-header{gap:4px;padding-bottom:4px;}.wv2-context{gap:4px;}.wv2-preview{padding:4px;}.wv2-footer{padding-top:4px;}.wv2-tablehead{padding:5px;}.wv2-step{padding:4px;}.wv2-value{min-height:26px;padding:4px;}}
    @media(max-width:480px){.wv2{padding:5px;gap:6px;}.wv2-steps{font-size:11px;gap:2px;}.wv2-fields{gap:6px;}.wv2-toggles{gap:4px 8px;}}
    @media(max-height:350px){.wv2{overflow:auto;}.wv2-tablebox{min-height:100px;}}
    `;
    document.head.append(style);
    host.textContent = 'Завантаження тестового майстра…';
}
function RenderShell() {
    const host = document.getElementById('controlAddIn');
    if (!host) return;
    // Static demonstration only. No record access or business operations.
    host.innerHTML = `<main class="wv2">
      <header class="wv2-header"><h2>Майстер створення конфігурації продукту</h2><div class="wv2-steps"><span class="wv2-step wv2-done">✓ 1. СІМЕЙСТВО</span><span class="wv2-step wv2-current" aria-current="step">● 2. ПАРАМЕТРИ</span><span class="wv2-step">○ 3. ПЕРЕВІРКА</span></div></header>
      <section class="wv2-context"><h3>Поточна конфігурація</h3><div class="wv2-fields"><div class="wv2-field"><span>Сімейство</span><div class="wv2-value">БЕТОН М350</div></div><div class="wv2-field"><span>Базовий товар</span><div class="wv2-value wv2-lookup"><span>Бетон М350 C20/25</span><span>…</span></div></div></div>
      <div class="wv2-toggles"><span class="wv2-toggle"><i class="wv2-switch wv2-on"></i>Додати назву категорії/товару</span><span class="wv2-toggle"><i class="wv2-switch"></i>Прибрати пробіли</span><span class="wv2-toggle"><i class="wv2-switch"></i>Виводити виробника</span></div></section>
      <section class="wv2-tablebox"><div class="wv2-tablehead"><h3>Параметри конфігурації</h3><span class="wv2-link">＋ Новий рядок</span></div><div class="wv2-scroll" tabindex="0" aria-label="Демонстраційні параметри"><table><colgroup><col style="width:32%"><col style="width:19%"><col style="width:23%"><col><col style="width:56px"></colgroup><thead><tr><th>Параметр</th><th>Тип</th><th>Значення</th><th>Відображення</th><th aria-label="Дії"></th></tr></thead><tbody></tbody></table><div class="wv2-add">＋ Виберіть параметр</div></div></section>
      <section class="wv2-preview"><span>Попередній перегляд назви · Буде створено варіант</span><span class="wv2-name">Бетон М350 C20/25 S4 W6 F150</span></section>
      <footer class="wv2-footer"><span class="wv2-note" style="margin-right:auto;align-self:center">Демонстраційний макет</span><button disabled>Скасувати</button><button disabled>Назад</button><button disabled class="wv2-primary">Далі</button></footer></main>`;
    host.querySelector('.wv2-scroll').setAttribute('aria-label','Параметри конфігурації');
}
function RenderState(data) {
    const state=JSON.parse(data), host=document.getElementById('controlAddIn');
    const scroll=host.querySelector('.wv2-scroll')?.scrollTop || 0;
    if (!host.querySelector('.wv2')) RenderShell();
    const invoke=(name,args=[])=>Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(name,args);
    const button=(label,fn,disabled=false)=>{const b=document.createElement('button');b.type='button';b.textContent=label;b.disabled=disabled;b.onclick=fn;return b;};
    const fields=host.querySelectorAll('.wv2-value');
    fields[0].replaceChildren(button(state.family||'Виберіть сімейство',()=>invoke('FamilyLookupRequested')));
    fields[1].replaceChildren(button(state.base||'Виберіть товар',()=>invoke('BaseLookupRequested'),!state.hasDraft||!state.baseAvailable),button('×',()=>invoke('ClearBaseRequested'),!state.base));
    const review=!!state.review;
    const steps=host.querySelectorAll('.wv2-step');
    steps[0].className='wv2-step '+(state.hasDraft?'wv2-done':'wv2-current');
    steps[1].className='wv2-step '+(state.hasDraft?'wv2-current':'');
    steps[0].textContent=(state.hasDraft?'✓':'●')+' 1. СІМЕЙСТВО';steps[1].textContent=(state.hasDraft?'●':'○')+' 2. ПАРАМЕТРИ';
    steps[0].removeAttribute('aria-current');steps[1].removeAttribute('aria-current');steps[state.hasDraft?1:0].setAttribute('aria-current','step');
    if(review){steps[1].className='wv2-step wv2-done';steps[1].textContent='✓ 2. ПАРАМЕТРИ';steps[1].removeAttribute('aria-current');}
    steps[2].className='wv2-step '+(review?'wv2-current':'');steps[2].textContent=(review?'●':'○')+' 3. ПЕРЕВІРКА';
    if(review)steps[2].setAttribute('aria-current','step');else steps[2].removeAttribute('aria-current');
    const toggles=host.querySelectorAll('.wv2-toggle');
    const options=[['includeBase','Додати назву категорії/товару'],['compact','Прибрати пробіли'],['manufacturer','Виводити виробника']];
    options.forEach(([key,label],i)=>{
        const input=document.createElement('input');input.type='checkbox';input.setAttribute('role','switch');input.checked=!!state[key];input.disabled=!state.hasDraft||i===2;
        input.onchange=()=>invoke('NamingOptionChanged',[key,input.checked]);
        const wrapper=document.createElement('label');wrapper.className='wv2-toggle';wrapper.append(input,document.createTextNode(label));
        if(i===2)wrapper.title='Не підтримується поточною моделлю конфігуратора';
        toggles[i].replaceWith(wrapper);
    });
    const body=host.querySelector('tbody');body.replaceChildren();
    for(const row of state.rows){
        const tr=document.createElement('tr');
        const cell=(value)=>{const td=document.createElement('td');if(typeof value==='string')td.textContent=value;else td.append(value);tr.append(td);return td;};
        cell(row.name||row.code);cell(row.caption);
        if(row.type==='Controlled Value'||row.type==='Reference') cell(button(row.display||row.controlled||'Виберіть…',()=>invoke(row.type==='Reference'?'ReferenceValueLookupRequested':'ControlledValueLookupRequested',[row.code])));
        else if(['Decimal','Integer','Text','Boolean','Date'].includes(row.type)){
            const input=document.createElement('input');input.type=row.type==='Boolean'?'checkbox':row.type==='Date'?'date':'text';
            if(row.type==='Boolean')input.checked=row.boolean;else input.value=row[row.type.toLowerCase()]||'';
            input.setAttribute('aria-label',row.name||row.code);input.style.maxWidth='100%';input.style.width=row.type==='Boolean'?'auto':'100%';
            input.onchange=()=>invoke('ValueChanged',[row.code,row.type+' Value',row.type==='Boolean'?String(input.checked):input.value]);cell(input);
        } else cell('');
        cell(row.display||'');
        const actions=cell('');actions.className='wv2-actions';
        if(row.mandatory===false){const del=button('×',()=>invoke('DeleteRowRequested',[row.code]));del.title='Видалити параметр';del.setAttribute('aria-label','Видалити параметр '+(row.name||row.code));actions.append(del);}
        body.append(tr);
    }
    const add=host.querySelector('.wv2-add');add.replaceChildren(button('＋ Виберіть параметр',()=>invoke('ParameterLookupRequested'),!state.hasDraft||!state.canAddParameter));
    const top=host.querySelector('.wv2-tablehead');top.lastElementChild.replaceWith(button('＋ Новий рядок',()=>invoke('ParameterLookupRequested'),!state.hasDraft||!state.canAddParameter));
    host.querySelector('.wv2-name').textContent=state.previewError?'Не вдалося сформувати назву: '+state.previewError:(state.previewName||'—');
    host.querySelector('.wv2-preview > span').textContent=!state.hasDraft?'Попередній перегляд назви':state.variantMode?'Попередній перегляд назви · Варіант товару':'Попередній перегляд назви · Товар';
    host.querySelector('.wv2-note').textContent=review?'Перевірте значення. Товар або варіант створюється окремо через ERP-проєкцію.':'';
    host.querySelector('.wv2-tablehead h3').textContent=review?'Перевірка параметрів':'Параметри конфігурації';
    if(review){
        host.querySelectorAll('.wv2-context button,.wv2-context input,.wv2-tablebox button,.wv2-tablebox input').forEach(el=>el.disabled=true);
        host.querySelectorAll('.wv2-actions button').forEach(el=>el.hidden=true);
    }
    const footer=host.querySelectorAll('.wv2-footer button');
    footer[1].disabled=!review;footer[1].onclick=()=>invoke('BackRequested');
    footer[2].textContent=review?'Завершити':'Далі';footer[2].disabled=!state.hasDraft;
    footer[2].onclick=()=>invoke(review?'FinishRequested':'NextRequested');
    const cancel=host.querySelector('.wv2-footer button');cancel.disabled=false;cancel.onclick=()=>invoke('CancelRequested');
    host.querySelector('.wv2-scroll').scrollTop=scroll;
}
