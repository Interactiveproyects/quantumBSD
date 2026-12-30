// DesktopIcons.qml and the Materium editor share one layout per demo shell.
function desktopEditor({desk,widgets,button,openApp,windows,togglePanel,tick,syncTrack,
                        temperature,hideWindows,showFiles,showSettings}) {
  const catalog = {
    clock:['Reloj','◷'], 'aero-clock':['Reloj de esfera','◴'], weather:['Clima','☀'],
    notes:['Notas','✎'], sysmon:['Uso del PC','▥'], music:['Música','♫']
  };
  const context=document.createElement('div'), picker=document.createElement('aside');
  context.className='desktop-context';
  context.role='menu';
  picker.className='widget-picker';
  picker.setAttribute('aria-label','Editar escritorio');
  context.hidden=picker.hidden=true;
  desk.append(context,picker);
  const states=new Map(), texts=new Map();
  let state, storageKey, gesture, suppress=false, layer=1, anchor;
  const clamp=n=>Math.max(0,Math.min(1,n));
  const fresh=()=>({added:[],defaults:{},size:'medium',icons:true,order:''});
  function save() {
    try {localStorage.setItem(storageKey,JSON.stringify(state));} catch {}
  }
  function placed(node,item) {
    node.style.left=(item.x*100)+'%';
    node.style.top=(item.y*100)+'%';
    node.style.translate=(-item.x*100)+'% '+(-item.y*100)+'%';
    node.style.right=node.style.bottom='auto';
  }
  function movable(node,item) {
    node.dataset.movable=item.id;
    if (item.removed) node.hidden=true;
    if (Number.isFinite(item.x) && Number.isFinite(item.y)) placed(node,item);
    node.title=(node.title||'Widget')+' · Arrastrá para mover · Clic derecho para quitar';
  }
  function create(item) {
    const type=item.type;
    let node;
    const html={
      clock:'<b class="live-time"></b><small>'+new Date().toLocaleDateString('es',{weekday:'long',day:'numeric',month:'long'})+'</small>',
      'aero-clock':'<i></i><i></i>',
      weather:'<span>☀</span><div><b>'+temperature()+'</b><br>Buenos Aires · Demo</div>',
      sysmon:'<small>Uso del PC · Demo</small>'+['Procesador','Memoria','Disco'].map((name,i)=>{
        const value=[13,40,91][i];
        return '<span>'+name+' <b>'+value+' %</b></span><i style="--level:'+value+'%"></i>';
      }).join(''),
      music:'<span class="track"></span><span class="song-name"></span>'
    };
    if (type==='notes') {
      node=document.createElement('div');
      node.innerHTML='<strong>✎　Notas</strong><textarea aria-label="Nota del escritorio" placeholder="Escribí algo para no olvidarlo…" maxlength="4000"></textarea>';
      const pad=node.lastChild;
      pad.value=texts.get(item.id)||'';
      pad.oninput=()=>texts.set(item.id,pad.value);
      widgets.append(node);
    } else {
      node=button(widgets,catalog[type][0],()=>{
        if (type==='weather') openApp('weather');
        else if (type==='music') openApp('audio');
        else if (type==='sysmon') {
          openApp('center');
          windows.get('center').querySelector('.center-tabs button:nth-child(5)').click();
        } else togglePanel('calendar');
      });
      node.innerHTML=html[type];
    }
    node.className='q-widget '+(type==='aero-clock'?type:'q-'+type);
    movable(node,item);
    return node;
  }
  function icons() {
    const list=[...widgets.querySelectorAll('.shortcut')];
    for (const [index,node] of list.entries()) {
      node.hidden=!state.icons;
      node.dataset.origin ??= String(index);
    }
    const compare={
      name:(a,b)=>a.title.localeCompare(b.title,'es'),
      size:(a,b)=>b.textContent.length-a.textContent.length,
      type:(a,b)=>a.dataset.icon.localeCompare(b.dataset.icon),
      date:(a,b)=>b.dataset.origin-a.dataset.origin
    }[state.order];
    if (compare) widgets.prepend(...list.sort(compare));
    widgets.dataset.size=state.size;
  }
  function restore() {
    cancel();
    dismiss();
    storageKey='quantum-demo.widgets.1.'+desk.dataset.theme;
    if (!states.has(storageKey)) {
      let data=fresh();
      try {
        const stored=JSON.parse(localStorage.getItem(storageKey));
        if (Array.isArray(stored?.added) && stored.defaults) {
          data=stored;
          data.added=data.added.filter(item=>item && Object.hasOwn(catalog,item.type) && Number.isFinite(item.x) && Number.isFinite(item.y));
        }
      } catch {}
      states.set(storageKey,data);
    }
    state=states.get(storageKey);
    for (const node of widgets.querySelectorAll('.aero-clock,.sticky-note,.live-date,.ambient,.atmosphere,.sun-clock,.satellite')) {
      const id='base-'+node.classList[node.classList.length-1];
      movable(node,state.defaults[id]??={id});
    }
    for (const item of state.added) create(item);
    icons();
  }
  function remove(node) {
    const id=node.dataset.movable;
    if (id.startsWith('base-')) {
      state.defaults[id].removed=true;
      node.hidden=true;
    } else {
      state.added=state.added.filter(item=>item.id!==id);
      texts.delete(id);
      node.remove();
    }
    save();
  }
  function point(node,x,y,dx,dy) {
    const rect=widgets.getBoundingClientRect();
    const w=node.offsetWidth*rect.width/widgets.offsetWidth, h=node.offsetHeight*rect.height/widgets.offsetHeight;
    const position={x:clamp((x-rect.left-(dx??w/2))/Math.max(1,rect.width-w)),
                    y:clamp((y-rect.top-(dy??h/2))/Math.max(1,rect.height-h))};
    const tray=desk.querySelector('.shell-tray').getBoundingClientRect();
    const edgeX=(tray.left-rect.left-w-2)/Math.max(1,rect.width-w);
    const edgeY=(tray.top-rect.top-h-2)/Math.max(1,rect.height-h);
    if (position.x>edgeX && position.y>edgeY && tray.top<rect.bottom) {
      if ((position.x-edgeX)*rect.width<(position.y-edgeY)*rect.height) position.x=clamp(edgeX);
      else position.y=clamp(edgeY);
    }
    return position;
  }
  function add(type) {
    const item={type,id:Date.now().toString(36)+'-'+state.added.length,x:.5,y:.5};
    const node=create(item);
    tick();
    syncTrack();
    const rect=widgets.getBoundingClientRect();
    const [x,y]=anchor||[.5,.5];
    const others=[...widgets.querySelectorAll('[data-movable]:not([hidden]),.shortcut:not([hidden])')]
      .filter(other=>other!==node).map(other=>other.getBoundingClientRect());
    let best, min=Infinity;
    // Prefer the point clicked, then the closest free spot.
    for(let i=-1;i<63;i++){
      const p=point(node,rect.x+rect.width*(i<0?x:(i%9+.5)/9),rect.y+rect.height*(i<0?y:(Math.floor(i/9)+.5)/7));
      const w=node.offsetWidth*rect.width/widgets.offsetWidth, h=node.offsetHeight*rect.height/widgets.offsetHeight;
      const l=rect.left+p.x*(rect.width-w), t=rect.top+p.y*(rect.height-h);
      let score=Math.hypot(l+w/2-rect.left-x*rect.width,t+h/2-rect.top-y*rect.height);
      for (const r of others) score+=Math.max(0,Math.min(l+w,r.right)-Math.max(l,r.left))*Math.max(0,Math.min(t+h,r.bottom)-Math.max(t,r.top));
      if(score<min){min=score;best=p;}
      if(!score) break;
    }
    Object.assign(item,best);
    placed(node,item);
    node.style.zIndex=++layer;
    state.added.push(item);
    save();
    dismiss();
    node.querySelector('textarea')?.focus({preventScroll:true});
  }
  function dismiss() {
    context.hidden=picker.hidden=true;
    widgets.classList.remove('editing');
  }
  function gallery() {
    dismiss();
    hideWindows();
    picker.hidden=false;
    picker.innerHTML='<strong>Editar escritorio</strong><small>Widgets</small><input type="search" placeholder="Buscar widgets" aria-label="Buscar widgets"><div class="widget-list"></div>';
    const list=picker.lastChild, search=picker.querySelector('input');
    for (const [key,[name,icon]] of Object.entries(catalog)) {
      const b=button(list,name,()=>add(key));
      b.dataset.kind=key;
      b.innerHTML='<span>'+icon+'</span>'+name+' <b>＋</b>';
    }
    const removed=[...widgets.querySelectorAll('[data-movable][hidden]')];
    if (removed.length) {
      const restoreButton=button(list,'Restaurar originales',()=>{
        for (const node of removed) {
          node.hidden=false;
          state.defaults[node.dataset.movable].removed=false;
        }
        save();
        dismiss();
      });
      restoreButton.innerHTML='<span>↺</span>Restaurar originales';
    }
    search.oninput=()=>{
      for(const b of list.children) b.hidden=!b.title.toLowerCase().includes(search.value.toLowerCase());
    };
    search.onkeydown=e=>{if (e.key==='Enter') list.querySelector('button:not([hidden])')?.click();};
    button(picker,'Listo',dismiss).append('Listo');
    widgets.classList.add('editing');
  }
  function showMenu(x,y,node) {
    dismiss();
    const r=widgets.getBoundingClientRect();
    anchor=[clamp((x-r.left)/r.width),clamp((y-r.top)/r.height)];
    const d=desk.getBoundingClientRect();
    const left=(x-d.left)*desk.offsetWidth/d.width, top=(y-d.top)*desk.offsetHeight/d.height;
    context.hidden=false;
    function list(entries,back) {
      context.replaceChildren();
      const render=([label,action,symbol])=>{
        if (!label) {context.append(document.createElement('hr'));return;}
        const submenu=Array.isArray(action);
        const b=button(context,label,()=>{
          if (submenu) return list(action,()=>list(entries,back));
          dismiss();
          action();
        });
        b.role='menuitem';
        if(submenu) b.setAttribute('aria-haspopup','menu');
        b.innerHTML='<i>'+(symbol||'')+'</i><span>'+label+'</span>'+(submenu?'›':'');
      };
      if (back) render(['Volver',back,'‹']);
      entries.forEach(render);
      context.scrollTop=0;
      context.style.left=Math.max(0,Math.min(left,desk.clientWidth-context.offsetWidth))+'px';
      context.style.top=Math.max(0,Math.min(top,desk.clientHeight-context.offsetHeight))+'px';
      context.querySelector('button').focus({preventScroll:true});
    }
    if (node) return list([['Quitar widget',()=>remove(node),'×']]);
    const change=(field,value)=>()=>{state[field]=value;icons();save();};
    const view=['grandes','medianos','pequeños'].map((label,i)=>{
      const size=['large','medium','small'][i];
      return ['Íconos '+label,change('size',size),state.size===size?'✓':''];
    });
    view.push([],['Mostrar los íconos del escritorio',change('icons',!state.icons),state.icons?'✓':'']);
    const order=['Nombre','Tamaño','Tipo de elemento','Fecha de modificación'].map((name,i)=>[name,change('order',['name','size','type','date'][i])]);
    const background=['Cambiar fondo de pantalla',()=>showSettings('Fondo y colores'),'▧'];
    const personalize=['Personalizar',()=>showSettings('Inicio'),'◈'];
    const refresh=()=>{icons();tick();syncTrack();};
    const standard=[
      ['Ver',view,'◉'],['Ordenar por',order,'⇅'],['Actualizar',refresh,'↻'],[],
      ['Nuevo',[['Carpeta',()=>showFiles('new-folder'),'▱'],['Documento de texto',()=>showFiles('new-text'),'▤']],'⊞'],
      ['Widgets',gallery,'▦'],[],['Abrir en Terminal',()=>openApp('term'),'>_'],
      ['Abrir la carpeta Escritorio',()=>showFiles('Escritorio'),'▱'],[],background,
      ['Configuración de pantalla',()=>showSettings('Pantalla'),'▣'],['Editar escritorio',gallery,'✎'],personalize
    ];
    if (desk.dataset.theme==='1') list([
      ['Ajustes',personalize[1],'⚙'],background,['Widgets',gallery,'▦'],['Editar widgets',gallery,'✎'],
      ['Editar barra y dock',()=>showSettings('Barra y dock'),'☷'],[],['Recargar shell',refresh,'↻'],['Más opciones',standard,'⋯']
    ]);
    else list(standard);
  }
  function target(e) {
    return e.target.closest('[data-movable]');
  }
  function onDesktop(e) {
    return e.target===widgets || !!target(e) && !e.target.closest('textarea');
  }
  widgets.addEventListener('contextmenu',e=>{
    if (!onDesktop(e) && !target(e)) return;
    if (gesture) suppress=true;
    e.preventDefault();
    cancel();
    showMenu(e.clientX,e.clientY,target(e));
  });
  function cancel() {
    if (!gesture) return;
    clearTimeout(gesture.timer);
    gesture.node?.classList.remove('moving');
    gesture=null;
  }
  widgets.addEventListener('pointerdown',e=>{
    if (!e.isPrimary || e.button!==0 || !onDesktop(e)) return;
    cancel();
    suppress=false;
    const node=target(e), r=node?.getBoundingClientRect();
    gesture={node,id:e.pointerId,x:e.clientX,y:e.clientY,dx:e.clientX-r?.left,dy:e.clientY-r?.top};
    if (node) {
      node.style.zIndex=++layer;
      e.target.setPointerCapture(e.pointerId);
    }
    if (e.pointerType!=='mouse') gesture.timer=setTimeout(()=>{
      suppress=true;
      cancel();
      showMenu(e.clientX,e.clientY,node);
    },530);
  });
  widgets.addEventListener('pointermove',e=>{
    if (gesture?.id!==e.pointerId) return;
    const {node,x,y,dx,dy}=gesture;
    if (!gesture.moved && Math.hypot(e.clientX-x,e.clientY-y)<5) return;
    clearTimeout(gesture.timer);
    if (!node) return;
    gesture.moved=suppress=true;
    if (!gesture.captured) {node.setPointerCapture(e.pointerId);gesture.captured=true;}
    node.classList.add('moving');
    const id=node.dataset.movable;
    const item=state.defaults[id]||state.added.find(o=>o.id===id);
    Object.assign(item,point(node,e.clientX,e.clientY,dx,dy));
    placed(node,item);
  });
  for (const name of ['pointerup','pointercancel']) window.addEventListener(name,e=>{
    if (gesture?.id!==e.pointerId) return;
    if (gesture.moved) save();
    cancel();
  });
  desk.addEventListener('click',e=>{
    if (suppress && e.detail) {e.preventDefault();e.stopPropagation();suppress=false;}
  },true);
  document.addEventListener('pointerdown',e=>{
    suppress=false;
    if (!context.contains(e.target) && !picker.contains(e.target)) dismiss();
  },true);
  desk.addEventListener('keydown',e=>{
    if(e.key==='Escape' && (!context.hidden || !picker.hidden)) {
      e.stopImmediatePropagation();e.preventDefault();dismiss();desk.focus({preventScroll:true});
    }
    if(e.key==='ContextMenu'||(e.key==='F10' && e.shiftKey)) {
      if(e.target.closest('article,textarea,input')) return;
      const r=(target(e)||widgets).getBoundingClientRect();
      e.preventDefault();showMenu(r.left+r.width/2,r.top+r.height/2,target(e));
    }
  },true);
  context.onkeydown=e=>{
    if(!['ArrowUp','ArrowDown'].includes(e.key)) return;
    e.preventDefault();
    const buttons=[...context.querySelectorAll('button')];
    buttons[(buttons.indexOf(e.target)+(e.key==='ArrowUp'?-1:1)+buttons.length)%buttons.length].focus();
  };
  return {restore,dismiss};
}
