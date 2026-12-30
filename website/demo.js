(() => {
  const desk = document.querySelector('#desk');
  const screen = desk.parentElement;
  const enter = document.querySelector('#try-desktop');
  const expanded = document.querySelector('#expanded');
  const workspace = desk.querySelector('.workspace');
  const launcher = desk.querySelector('.launcher');
  const tasks = desk.querySelector('.tasks');
  const menuButton = desk.querySelector('[data-action=menu]');
  const zoom = desk.querySelector('[data-action=expand]');
  const windows = new Map();
  let note = '', top = 0, clockTimer;

  const apps = {
    center: ['Centro Quantum','#af92ff','M12 2 22 8v9l-10 5L2 17V8Z M2 8l10 6 10-6 M12 14v8',center],
    files: ['Archivos','#ffd46a','M2 6h8l2 2h10v12H2Z M2 11h20',files],
    notes: ['Notas','#9ee4ff','M5 3h14v18H5Z M8 8h8 M8 12h8 M8 16h5',notes],
    term: ['Terminal','#9eeabd','M2 4h20v16H2Z M6 9l3 3-3 3 M12 15h5',terminal],
    weather: ['Clima','#91dbff','M5 17a4 4 0 0 1 0-8 6 6 0 0 1 12 1 4 4 0 1 1 1 7Z',body=>{body.innerHTML='<img class="photo" src="assets/clima.jpg" alt="Clima de muestra en Buenos Aires, 24 grados">';}],
    settings: ['Personalizar','#ff9dc6','M3 7h6m4 0h8M3 17h10m4 0h4 M9 4h4v6H9Z M13 14h4v6h-4Z',settings]
  };
  function button(parent,label,click,icon) {
    const b = document.createElement('button');
    b.title = label;
    b.setAttribute('aria-label',label);
    if (icon) b.dataset.icon=icon;
    if (icon) b.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="'+apps[icon][1]+'" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"><path d="'+apps[icon][2]+'"/></svg>';
    b.onclick = click;
    parent.append(b);
    return b;
  }
  function shortcut(parent,id) {
    const b = button(parent,apps[id][0],()=>openApp(id),id);
    b.append(apps[id][0]);
    if (parent===launcher) {
      const detail=document.createElement('small');
      detail.textContent={center:'Bienvenida y herramientas del sistema',files:'Capturas y documentos',notes:'Editor de texto',term:'Consola de demostración',weather:'Pronóstico de ejemplo',settings:'Escritorios y fondos'}[id];
      b.append(detail);
    }
    return b;
  }
  function grid(body) {
    const row = document.createElement('div');
    row.className = 'grid';
    body.append(row);
    return row;
  }
  function center(body) {
    body.classList.add('quantum-home');
    const tabs=document.createElement('div');
    tabs.className='center-tabs';
    for (const [label,id] of [['Inicio','center'],['Ajustes','settings'],['Archivos','files'],['Sistema','term']]) {
      button(tabs,label,()=>openApp(id)).append(label);
    }
    body.append(tabs);
    const welcome=document.createElement('div');
    welcome.className='welcome';
    welcome.innerHTML='<b>Bienvenido a QuantumBSD</b><small>2.9 Pulsar · Demo web</small>';
    body.append(welcome);
    const row = grid(body);
    const tips = {files:'Explorá las capturas de los cinco escritorios.',notes:'Escribí una nota durante esta sesión.',term:'Probá comandos en la terminal simulada.',settings:'Cambiá de interfaz y elegí tu fondo.',weather:'Consultá el pronóstico de ejemplo.'};
    for (const id of ['settings','files','term','notes','weather']) {
      const card=shortcut(row,id);
      const info=document.createElement('small');
      info.textContent=tips[id];
      card.append(info);
    }
  }
  function gallery(body,select) {
    const row = grid(body);
    desktops.forEach((figure,i)=>{
      const b = button(row,dots.children[i].ariaLabel,()=>select(i));
      const image = figure.querySelector('img').cloneNode();
      image.loading = 'eager';
      image.alt = '';
      b.append(image,dots.children[i].ariaLabel);
    });
  }
  function files(body) {
    body.innerHTML = '<strong>Imágenes / Escritorios</strong>';
    gallery(body,i=>{
      const image = desktops[i].querySelector('img').cloneNode();
      image.loading = 'eager';
      image.className = 'photo';
      body.replaceChildren();
      button(body,'← Imágenes',()=>files(body)).append('← Imágenes');
      body.append(image);
    });
    shortcut(grid(body),'notes').append(' · texto.txt');
  }
  function notes(body) {
    const pad = document.createElement('textarea');
    pad.placeholder = 'Escribí acá…';
    pad.setAttribute('aria-label','Nota temporal');
    pad.value = note;
    pad.oninput = ()=>{ note = pad.value; };
    body.append(pad);
  }
  function terminal(body) {
    const commands = {
      help:()=>Object.keys(commands).join('  '),
      uname:()=> 'FreeBSD 15.1-RELEASE amd64 · QuantumBSD 2.9',
      pwd:()=>'/home/demo', whoami:()=>'demo', ls:()=>'Imágenes  texto.txt',
      'cat texto.txt':()=>note, date:()=>new Date().toLocaleString('es'),
      clear:()=>''
    };
    body.innerHTML = '<pre>Terminal simulada · Escribí help</pre><input aria-label="Comando" placeholder="$" autocomplete="off" autocapitalize="off" spellcheck="false" maxlength="160">';
    const output = body.firstChild, input = body.lastChild;
    input.onkeydown = event=>{
      if (event.key !== 'Enter') return;
      const cmd = input.value.trim();
      const key = cmd === 'uname -a' ? 'uname' : cmd;
      const result = Object.hasOwn(commands,key) ? commands[key]() : 'Comando no disponible en la demo. Probá help.';
      output.textContent = key === 'clear' ? '' : (output.textContent+'\n$ '+cmd+'\n'+result).slice(-6000);
      input.value = '';
      body.scrollTop = body.scrollHeight;
    };
  }
  function settings(body) {
    body.innerHTML = '<strong>Estilo del escritorio</strong>';
    gallery(body,i=>{
      papers.delete(i);
      desk.style.removeProperty('--paper');
      showDesktop(i);
    });
    body.append('Fondo');
    const row = grid(body);
    for (const [name,file] of [['Cordillera','cordillera.jpg'],['Ondas','ondas.jpg'],['Laguna','laguna.webp']]) {
      const b = button(row,name,()=>{papers.set(current,'url(assets/'+file+')');desk.style.setProperty('--paper',papers.get(current));});
      const image = new Image();
      image.src = 'assets/'+file;
      image.alt = '';
      b.append(image,name);
    }
  }

  function menu(show) {
    launcher.hidden = !show;
    if (show) {
      panel.hidden=true;
      search.value='';
      search.oninput();
    }
    menuButton.setAttribute('aria-expanded',String(show));
  }
  function active() {
    let front;
    for (const win of windows.values()) {
      if (!win.hidden && (!front || +win.style.zIndex > +front.style.zIndex)) front = win;
    }
    return front;
  }
  function updateTasks() {
    const front = active();
    for (const b of tasks.children) {
      b.classList.toggle('running',windows.has(b.dataset.app));
      b.classList.toggle('active',!!front && front === windows.get(b.dataset.app));
    }
  }
  function focusWindow(win) {
    win.dataset.space=desk.dataset.space;
    win.hidden = false;
    win.style.zIndex = ++top;
    updateTasks();
  }
  function draggable(win,bar) {
    let drag;
    bar.onpointerdown = e=>{
      if (e.target.closest('button') || win.classList.contains('full') || workspace.clientWidth<=380 || e.button || !e.isPrimary) return;
      const rect = win.getBoundingClientRect();
      drag = {x:e.clientX-rect.left,y:e.clientY-rect.top};
      bar.setPointerCapture(e.pointerId);
    };
    bar.onlostpointercapture = ()=>{ drag = null; };
    bar.onpointermove = e=>{
      if (!drag || !bar.hasPointerCapture(e.pointerId)) return;
      if (win.getAttribute("aria-label")==="Centro Quantum") win.classList.add("moved");
      const r = workspace.getBoundingClientRect(), w = win.getBoundingClientRect();
      const limit = (x,max)=>Math.max(0,Math.min(x,max));
      win.style.left = 100*limit(e.clientX-r.left-drag.x,r.width-w.width)/r.width+'%';
      win.style.top = 100*limit(e.clientY-r.top-drag.y,r.height-w.height)/r.height+'%';
    };
  }
  function closeApp(id) {
    windows.get(id).remove();
    windows.delete(id);
    updateTasks();
  }
  function openApp(id) {
    menu(false);
    panel.hidden=true;
    let win = windows.get(id);
    if (!win) {
      win = document.createElement('article');
      win.setAttribute('aria-label',apps[id][0]);
      win.style.left = (6+windows.size*3)+'%';
      win.style.top = (3+windows.size*3)+'%';
      win.innerHTML = '<header><span></span></header><div class="app-body"></div>';
      const bar = win.firstChild;
      bar.firstChild.textContent = apps[id][0];
      button(bar,'Minimizar',()=>{win.hidden=true;updateTasks();}).append('−');
      const max = button(bar,'Maximizar',()=>{
        const full = win.classList.toggle('full');
        max.title = full ? 'Restaurar' : 'Maximizar';
        max.setAttribute('aria-label',max.title);
      });
      max.dataset.action='max';
      max.append('□');
      button(bar,'Cerrar',()=>closeApp(id)).append('×');
      draggable(win,bar);
      win.onpointerdown = ()=>focusWindow(win);
      workspace.append(win);
      windows.set(id,win);
      apps[id][3](win.lastChild);
    }
    focusWindow(win);
    win.querySelector('textarea,input')?.focus({preventScroll:true});
  }
  launcher.innerHTML = '<strong>QuantumBSD · Demo web</strong>';
  for (const id of Object.keys(apps)) {
    shortcut(launcher,id);
    const pin = button(tasks,apps[id][0],()=>{
      const win = windows.get(id);
      if (win && win === active()) {win.hidden=true;updateTasks();}
      else openApp(id);
    },id);
    pin.dataset.app = id;
  }
  const bar = desk.querySelector('.taskbar');
  const exitButton = desk.querySelector('[data-action=exit]');
  const widgets = document.createElement('div');
  widgets.className = 'shell-widgets';
  workspace.prepend(widgets);
  const tray = document.createElement('div');
  tray.className = 'shell-tray';
  tray.append(zoom,exitButton);
  desk.append(tray);
  const panel = document.createElement('div');
  panel.className = 'shell-panel';
  panel.hidden = true;
  desk.append(panel);
  const search = document.createElement('input');
  search.placeholder = 'Buscar aplicaciones';
  search.setAttribute('aria-label',search.placeholder);
  search.oninput = ()=>{
    for (const b of launcher.querySelectorAll('button')) {
      b.hidden = !b.title.toLowerCase().includes(search.value.toLowerCase());
    }
  };
  search.onkeydown = e=>{
    if (e.key === 'Enter') launcher.querySelector('button:not([hidden])')?.click();
  };
  launcher.append(search);
  const quick = button(bar,'Centro de control',()=>togglePanel('controls'));
  quick.className = 'system-tray';
  quick.innerHTML = '<svg viewBox="0 0 40 20" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M1 6 Q10 -1 19 6 M4 9 Q10 4 16 9 M7 12 Q10 9 13 12 M10 15v2 M23 8h3l5-4v12l-5-4h-3Z M34 7q3 3 0 6 M36 4q6 6 0 12"/></svg>';
  const clock = bar.querySelector('time');
  const dateButton = button(bar,'Calendario',()=>togglePanel('calendar'));
  dateButton.append(clock);
  const player = button(bar,'Música',()=>music.click());
  player.className = 'now-playing';
  bar.insertBefore(player,quick);
  function widget(name,label,action,html,parent=widgets) {
    const b = button(parent,label,action);
    b.className = name;
    b.innerHTML = html;
    return b;
  }
  function togglePanel(kind) {
    const hide = !panel.hidden && panel.dataset.panel === kind;
    menu(false);
    panel.hidden = hide;
    if (hide) return;
    panel.dataset.panel = kind;
    panel.replaceChildren();
    const title = document.createElement('strong');
    title.textContent = kind==='controls' ? 'Centro de control' : new Date().toLocaleDateString('es',{month:'long',year:'numeric'});
    panel.append(title);
    widget('dismiss','Cerrar panel',()=>panel.hidden=true,'×',panel);
    if (kind === 'calendar') {
      const month = document.createElement('div'), now = new Date();
      month.className = 'month';
      for (const day of 'LMXJVSD') month.append(Object.assign(document.createElement('b'),{textContent:day}));
      const first = new Date(now.getFullYear(),now.getMonth(),1);
      for (let i=0;i<(first.getDay()+6)%7;i++) month.append(document.createElement('i'));
      for (let i=1;first.getMonth()===now.getMonth();first.setDate(++i)) {
        month.append(Object.assign(document.createElement(i===now.getDate()?'mark':'span'),{textContent:i}));
      }
      panel.append(month);
      widget('panel-note','Notas',()=>openApp('notes'),'✎ &nbsp; Notas',panel);
      return;
    }
    const controls = document.createElement('div');
    controls.className = 'switches';
    panel.append(controls);
    widget('track','Música',()=>music.click(),'',controls);
    widget('','Notas',()=>openApp('notes'),'✎',controls);
    widget('','Personalizar',()=>openApp('settings'),'☷',controls);
    widget('','Ampliar o restaurar',()=>enlarge(!expanded.open),'⛶',controls);
    const volume = document.createElement('input');
    Object.assign(volume,{type:'range',min:0,max:100,value:lotus.volume*100});
    volume.setAttribute('aria-label','Volumen de música');
    volume.oninput = ()=>{lotus.volume=Number(volume.value)/100;};
    panel.append(volume);
    const notifications = document.createElement('div');
    notifications.className='notifications';
    notifications.innerHTML = 'Notificaciones<div><span>• ᴗ •</span></div>Todo al día';
    panel.append(notifications);
    widget('power-mode','Modo de energía de la demo',()=>{
      desk.classList.toggle('saving');
      panel.querySelector('.power-mode').textContent = desk.classList.contains('saving')?'Ahorro de energía':'Equilibrado';
    },desk.classList.contains('saving')?'Ahorro de energía':'Equilibrado',panel);
    syncTrack();
  }
  function syncTrack() {
    const playing = !lotus.paused;
    player.textContent = playing?'Ⅱ   Lotus waters':'▷   Música';
    for (const b of desk.querySelectorAll('.track')) b.textContent = playing?'Ⅱ':'▶';
    const song = widgets.querySelector('.song-name');
    if (song) song.textContent = playing?'Lotus waters':'En pausa';
  }
  for (const event of ['play','pause']) lotus.addEventListener(event,syncTrack);
  function tick() {
    const now = new Date();
    clock.textContent = now.toLocaleTimeString('es',{hour:'2-digit',minute:'2-digit'});
    for (const item of widgets.querySelectorAll('.live-time')) item.textContent=clock.textContent;
    if (current===3) clock.textContent=clock.textContent.replace(':','\n');
    const date = widgets.querySelector('.live-date');
    if (date) date.innerHTML = '<b>'+now.getDate()+'</b> '+now.toLocaleDateString('es',{month:'long'});
    widgets.style.setProperty('--hour',(now.getHours()*30+now.getMinutes()/2)+'deg');
    widgets.style.setProperty('--minute',now.getMinutes()*6+'deg');
  }
  function island() {
    widget('island','Calendario',()=>togglePanel('calendar'),'<i></i><span class="live-time"></span>');
  }
  function winztum() {
    island();
    widget('aero-clock','Calendario',()=>togglePanel('calendar'),'<i></i><i></i>');
    widget('sticky-note','Notas',()=>openApp('notes'),'✎ &nbsp; Notas');
  }
  function materium() {
    widget('live-date','Calendario',()=>togglePanel('calendar'),'');
    widget('ambient','Música',()=>music.click(),'<span class="track"></span><span class="song-name"></span>');
    widget('atmosphere','Clima de muestra',()=>openApp('weather'),'ATMÓSFERA / LOCAL<b>24°　☀</b>Buenos Aires · Demo');
    widget('sun-clock','Calendario',()=>togglePanel('calendar'),'<i>☀</i><span class="live-time"></span>');
    widget('inir-menu','Aplicaciones',()=>menu(launcher.hidden),'⠿');
  }
  function serpantium() {
    const dock=document.createElement('div');
    dock.className='serp-dock';
    widgets.append(dock);
    for (const id of ['center','files']) button(dock,apps[id][0],()=>openApp(id),id);
  }
  function caelestial() {
    island();

  }
  function lunarium() {
    island();
    const spaces = document.createElement('div');
    spaces.className='satellite spaces';
    widgets.append(spaces);
    for (let i=1;i<=4;i++) {
      const b=widget('','Espacio '+i,()=>{
        desk.dataset.space=i;
        for (const item of spaces.children) item.setAttribute('aria-pressed',String(item===b));
        for (const win of windows.values()) win.hidden=win.dataset.space!==String(i);
        updateTasks();
      },String(i),spaces);
      b.setAttribute('aria-pressed',String(i===Number(desk.dataset.space)));
    }
    widget('satellite radio','Música',()=>music.click(),'<span class="track"></span> <span class="song-name"></span>');
    widget('satellite telemetry','Centro de control',()=>togglePanel('controls'),'<span>◉ Audio</span><span>◖))</span><span>☷ Controles</span><span>☼</span>');
    widget('orbit-menu','Aplicaciones',()=>menu(launcher.hidden),'✦ Aplicaciones');
  }
  const shells = [winztum,materium,serpantium,caelestial,lunarium];
  const papers = new Map();
  function renderShell() {
    menu(false);
    panel.hidden=true;
    widgets.replaceChildren();
    desk.dataset.space='1';
    if (papers.has(current)) desk.style.setProperty('--paper',papers.get(current));
    else desk.style.removeProperty('--paper');
    launcher.firstChild.textContent=dots.children[current].ariaLabel+' · Aplicaciones';
    for (const id of ['center','files','notes']) shortcut(widgets,id).className='shortcut';
    shells[current]();
    tick();
    syncTrack();
    desk.setAttribute('aria-label','Demo de '+dots.children[current].ariaLabel);
    for (const win of windows.values()) {win.dataset.space='1';win.hidden=true;}
    updateTasks();
    if ([0,2,3].includes(current)) {
      openApp('center');
      const centerWin=windows.get('center');
      centerWin.classList.remove('moved','full');
      centerWin.lastChild.scrollTop=0;
      const max=centerWin.querySelector('[data-action=max]');
      max.title='Maximizar';
      max.setAttribute('aria-label',max.title);
    }
    if (current===2) togglePanel('controls');
    if (current===3) menu(true);
    launcher.scrollTop=0;
  }
  desk.addEventListener('shellchange',()=>{if (!desk.hidden) renderShell();});
  menuButton.onclick = ()=>menu(launcher.hidden);
  desk.addEventListener('pointerdown',e=>{
    if (tray.contains(e.target)) return;
    if (!launcher.contains(e.target) && !menuButton.contains(e.target) && !e.target.closest('.inir-menu,.orbit-menu')) menu(false);
    if (!panel.contains(e.target) && !e.target.closest('.system-tray,.telemetry,.island,.sun-clock,.live-date,.aero-clock,.cael-dash') && !dateButton.contains(e.target)) panel.hidden=true;
  });
  function enlarge(on) {
    if (on) {
      expanded.append(desk);
      expanded.showModal();
    } else {
      screen.append(desk);
      expanded.close();
    }
    zoom.setAttribute('aria-label',on?'Volver al equipo':'Ampliar');
    zoom.focus({preventScroll:true});
  }
  zoom.onclick = ()=>enlarge(!expanded.open);
  expanded.oncancel = event=>{event.preventDefault();enlarge(false);};
  function exit() {
    if (expanded.open) enlarge(false);
    menu(false);
    clearInterval(clockTimer);
    desk.hidden=true;
    enter.hidden=false;
    enter.focus({preventScroll:true});
  }
  desk.querySelector('[data-action=exit]').onclick = exit;
  desk.onkeydown = e=>{
    if (e.key !== 'Escape') return;
    e.preventDefault();
    e.stopPropagation();
    if (!panel.hidden) panel.hidden=true;
    else if (!launcher.hidden) menu(false);
    else if (active()) closeApp([...windows].find(([,win])=>win===active())[0]);
    else if (expanded.open) enlarge(false);
    else exit();
  };
  enter.onclick = event=>{
    if (event.detail && swiped) return;
    enter.hidden=true;
    desk.hidden=false;
    renderShell();
    clockTimer=setInterval(tick,10000);
    desk.tabIndex=-1;
    desk.focus({preventScroll:true});
  };
  enter.hidden=false;
})();
