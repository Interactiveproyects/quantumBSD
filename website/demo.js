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
    weather: ['Clima','#91dbff','M5 17a4 4 0 0 1 0-8 6 6 0 0 1 12 1 4 4 0 1 1 1 7Z',weather],
    audio: ['Música','#c7b0ff','M9 17V5l11-2v12 M9 17a3 3 0 1 1-3-3h3 M20 15a3 3 0 1 1-3-3h3',audioPlayer],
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
      detail.textContent={center:'Bienvenida y herramientas del sistema',files:'Capturas y documentos',notes:'Editor de texto',term:'Consola de demostración',weather:'Pronóstico de ejemplo',audio:'Reproductor de música',settings:'Escritorios y fondos'}[id];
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
    const tabs=document.createElement('div'), page=document.createElement('div');
    tabs.className='center-tabs';
    page.className='center-page';
    body.append(tabs,page);
    const tips = {files:'Explorá las capturas de los cinco escritorios.',notes:'Escribí una nota durante esta sesión.',term:'Probá comandos en la terminal simulada.',settings:'Cambiá el aspecto del escritorio y las ventanas.',weather:'Consultá el pronóstico de ejemplo.',audio:'Controlá la música de la página.'};
    function cards(ids) {
      const row=grid(page);
      for (const id of ids) {
        const card=shortcut(row,id);
        const info=document.createElement('small');
        info.textContent=tips[id];
        card.append(info);
      }
    }
    const pages={
      'Inicio':()=>{
        page.innerHTML='<div class="welcome"><b>Bienvenido a QuantumBSD</b><small>2.9 Pulsar · Demo web</small></div><strong>Empieza por aquí</strong>';
        cards(['settings','files','term','notes','weather','audio']);
      },
      'Tu perfil':()=>{
        page.innerHTML='<h3>Tu perfil</h3><p>Invitado · '+dots.children[current].ariaLabel+'</p><p>Las notas y preferencias duran hasta que recargues esta página.</p>';
        cards(['settings','notes']);
      },
      'Ajustes':()=>cards(['settings','audio','weather']),
      'Vengo de Windows':()=>{
        page.innerHTML='<h3>Vengo de Windows</h3><p>En Winztum, el átomo abre Inicio. En Archivos podés recorrer las carpetas de la demo. Personalizar te permite cambiar el escritorio.</p>';
        cards(['files','settings']);
      },
      'Sistema':()=>{
        page.innerHTML='<h3>QuantumBSD 2.9 Pulsar</h3><p>FreeBSD 15.1 · amd64</p><p>Estás en la demo web. La terminal simula los comandos y no modifica tu equipo.</p>';
        cards(['term']);
      },
      'Comunidad':()=>{page.innerHTML='<h3>Comunidad</h3><p><a href="https://sourceforge.net/projects/quantumbsd/" target="_blank" rel="noopener">QuantumBSD en SourceForge ↗</a></p><p><a href="https://github.com/Interactiveproyects/quantumBSD" target="_blank" rel="noopener">Proyecto en GitHub ↗</a></p>';},
      'Créditos':()=>{page.innerHTML='<h3>QuantumBSD</h3><p>Interactive Proyects × Telmo</p><p>Escritorios de la demo</p><p>'+[...dots.children].map(b=>b.ariaLabel).join(' · ')+'</p>';}
    };
    for (const [name,render] of Object.entries(pages)) {
      const tab=button(tabs,name,()=>{
        for (const b of tabs.children) b.setAttribute('aria-pressed',String(b===tab));
        page.replaceChildren();
        render();
        page.scrollTop=0;
      });
      tab.append(name);
    }
    tabs.firstChild.click();
  }
  let fahrenheit=false;
  // Forecast values from the original clima.py demo().
  function weather(body) {
    body.innerHTML='<div class="weather-tools"><b>☀ Clima</b><small>Demo · datos ficticios</small></div><div class="forecast"></div>';
    const tools=body.firstChild, forecast=body.lastChild;
    const units=['°C','°F'].map((unit,i)=>{
      const b=button(tools,unit,()=>{fahrenheit=!!i;paint();});
      b.append(unit);
      return b;
    });
    const temperature=n=>(fahrenheit?Math.round(n*1.8+32):n)+'°';
    function paint() {
      units.forEach((b,i)=>b.setAttribute('aria-pressed',String(!!i===fahrenheit)));
      forecast.innerHTML='<div class="conditions">Argentina<b>Buenos Aires</b><span>☀ '+temperature(24)+(fahrenheit?'F':'C')+'</span>Parcialmente nublado<br>Mín. '+temperature(17)+' · Máx. '+temperature(26)+'</div>'+
        '<div class="metrics"><div>Sensación térmica<b>'+temperature(26)+'</b></div><div>Humedad<b>68 %</b></div><div>Viento<b>13 km/h</b></div><div>Prob. de lluvia<b>15 %</b></div></div>'+
        '<div class="forecast-columns"><section><b>Próximas horas</b><div class="hourly"></div></section><section><b>Próximos 7 días</b><div class="daily"></div></section></div>';
      const hourly=forecast.querySelector('.hourly');
      [24,25,26,26,25,24,23,21,20,19,19,18].forEach((n,i)=>{
        const item=document.createElement('div');
        item.innerHTML=String((14+i)%24).padStart(2,'0')+':00<b>'+(i<6?'☀':'☾')+' '+temperature(n)+'</b>'+(i<5?5:15)+' %';
        hourly.append(item);
      });
      const daily=forecast.querySelector('.daily');
      [[17,26,15],[18,28,25],[19,27,65],[18,25,75],[17,26,25],[17,29,10],[19,30,5]].forEach(([lo,hi,rain],i)=>{
        const day=new Date();
        day.setDate(day.getDate()+i);
        const item=document.createElement('div');
        item.innerHTML='<span>'+(i?day.toLocaleDateString('es',{weekday:'short'}):'Hoy')+'</span>'+rain+'% '+temperature(lo)+'<meter min="0" max="15" value="'+(hi-lo)+'"></meter>'+temperature(hi);
        daily.append(item);
      });
      const badge=widgets.querySelector('.atmosphere b');
      for (const label of widgets.querySelectorAll('.q-weather b')) label.textContent=temperature(24);
      if (badge) badge.textContent=temperature(24)+'　☀';
    }
    paint();
  }
  function audioPlayer(body) {
    body.innerHTML='<div class="album"></div><div class="transport"><small>QuantumBSD · Música de fondo</small><b>Lotus waters</b><input type="range" aria-label="Posición" min="0" step="0.1"><output></output><div class="play-controls"></div></div>';
    const controls=body.querySelector('.play-controls'), seek=body.querySelector('input');
    widget('','Retroceder 10 segundos',()=>lotus.currentTime=Math.max(0,lotus.currentTime-10),'−10',controls);
    widget('track','Reproducir o pausar',()=>music.click(),'',controls);
    widget('','Avanzar 10 segundos',()=>lotus.currentTime=Math.min(lotus.duration||0,lotus.currentTime+10),'+10',controls);
    seek.oninput=()=>{if (Number.isFinite(lotus.duration)) lotus.currentTime=Number(seek.value);};
    syncTrack();
    syncProgress();
  }
  function syncProgress() {
    const win=windows.get('audio');
    if (!win || win.hidden || desk.hidden) return;
    const seek=win.querySelector('input');
    const duration=Number.isFinite(lotus.duration)?lotus.duration:0;
    const fmt=s=>Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0');
    seek.max=duration;
    seek.value=lotus.currentTime;
    win.querySelector('output').textContent=fmt(lotus.currentTime)+' / '+fmt(duration);
  }
  lotus.addEventListener('timeupdate',syncProgress);
  lotus.addEventListener('loadedmetadata',syncProgress);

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
  const desktopFiles=[];
  function files(body) {
    function browse(folder) {
      body.replaceChildren();
      const path=document.createElement('div');
      path.className='file-path';
      button(path,'Volver a Inicio',()=>browse('Inicio')).append('‹');
      path.append('Inicio'+(folder==='Inicio'?'':'  /  '+folder));
      const places=document.createElement('div');
      places.className='places';
      for (const name of ['Inicio','Imágenes','Documentos','Escritorio']) {
        const b=button(places,name,()=>browse(name));
        b.append(name);
        b.setAttribute('aria-pressed',String(name===folder));
      }
      const view=document.createElement('div');
      view.className='file-view';
      body.append(path,places,view);
      if (folder==='Inicio') {
        const row=grid(view);
        for (const name of ['Imágenes','Documentos']) button(row,name,()=>browse(name),'files').append(name);
      }
      if (folder==='Imágenes') gallery(view,i=>{
        const image=desktops[i].querySelector('img').cloneNode();
        image.loading='eager';
        image.className='photo';
        view.replaceChildren(image);
        path.replaceChildren();
        button(path,'Volver a Imágenes',()=>browse('Imágenes')).append('‹ Imágenes');
        path.append(dots.children[i].ariaLabel+'.jpg');
      });
      if (folder==='Escritorio') {
        const row=grid(view);
        for (const id of ['center','files','notes']) shortcut(row,id);
        for (const entry of desktopFiles) {
          button(row,entry.name,()=>entry.folder?browse(entry.name):editDocument(entry),entry.folder?'files':'notes').append(entry.name);
        }
        return;
      }
      if (folder.startsWith('Nueva carpeta')) {
        button(view,'Volver al Escritorio',()=>browse('Escritorio')).append('‹ Escritorio');
        view.append('Carpeta vacía');
        return;
      }
      if (folder!=='Imágenes') button(grid(view),'Abrir texto.txt',()=>openApp('notes'),'notes').append('texto.txt');
    }
    body.browse=browse;
    browse('Imágenes');
  }
  function editDocument(entry) {
    openApp('notes');
    const body=windows.get('notes').lastChild;
    body.firstChild.firstChild.textContent='✎　'+entry.name+' ';
    const pad=body.lastChild;
    pad.value=entry.text;
    pad.oninput=()=>{
      entry.text=pad.value;
      body.querySelector('output').textContent=entry.text.length+' caracteres';
    };
    pad.oninput();
    body.dataset.document=entry.name;
  }
  function notes(body) {
    body.innerHTML='<div class="note-tools">✎　texto.txt <output></output></div><textarea aria-label="Nota temporal" placeholder="Escribí algo para no olvidarlo…"></textarea>';
    const pad=body.lastChild;
    pad.value=note;
    pad.oninput=()=>{
      note=pad.value;
      body.querySelector('output').textContent=note.length+' caracteres';
      const sticky=widgets.querySelector('.sticky-note');
      if (sticky) sticky.textContent=note.slice(0,38)||'✎ Notas';
    };
    pad.oninput();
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
    body.onclick = ()=>input.focus({preventScroll:true});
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
    const nav=document.createElement('div'), page=document.createElement('div');
    nav.className='places';
    page.className='style-page';
    body.append(nav,page);
    const styles=()=>gallery(page,i=>{
      papers.delete(i);
      desk.style.removeProperty('--paper');
      showDesktop(i);
      if (!body.parentElement.hidden) select('Inicio');
    });
    function wallpaper() {
      const row=grid(page);
      for (const [name,file] of [['Cordillera','cordillera.jpg'],['Ondas','ondas.jpg'],['Laguna','laguna.webp'],['Yami','yami.jpg'],['Órbita','orbita.png']]) {
        const b=button(row,name,()=>{
          papers.set(current,'url(assets/'+file+')');
          desk.style.setProperty('--paper',papers.get(current));
          for (const choice of row.children) choice.setAttribute('aria-pressed',String(choice===b));
        });
        const image=new Image();
        image.src='assets/'+file;
        image.alt='';
        image.loading='lazy';
        b.append(image,name);
      }
    }
    function select(name) {
      for (const b of nav.children) b.setAttribute('aria-pressed',String(b.title===name));
      page.innerHTML='<h3>'+(name==='Inicio'?'Personalizar':name)+'</h3>';
      if (name==='Inicio') {
        const hero=button(page,'Cambiar de estilo',()=>select('Estilos'));
        hero.className='style-hero';
        hero.innerHTML='<span>TU ESTILO ACTUAL<b>'+dots.children[current].ariaLabel+'</b>Cambiar de estilo →</span>';
        hero.append(desktops[current].querySelector('img').cloneNode());
        styles();
        wallpaper();
      } else if (name==='Estilos') styles();
      else if (name==='Fondo y colores') wallpaper();
      else if (name==='Pantalla') {
        page.append('Vista de la demo');
        button(grid(page),'Cambiar tamaño',()=>enlarge(!expanded.open)).append('Ampliar o volver al equipo');
      } else if (name==='Barra y dock') {
        for (const label of ['Normal','Compacta']) {
          const b=button(page,label,()=>{desk.classList.toggle('compact-bar',label==='Compacta');select(name);});
          b.append(label);
          b.setAttribute('aria-pressed',String(desk.classList.contains('compact-bar')===(label==='Compacta')));
        }
      }
      else {
        page.append('Animación de apertura y cierre');
        const row=grid(page);
        for (const [label,value] of [['Zoom',true],['Sin animación',false]]) {
          const b=button(row,label,()=>{motionEnabled=value;select('Ventanas');});
          b.append(label);
          b.setAttribute('aria-pressed',String(motionEnabled===value));
        }
        if (reducedMotion.matches) page.append('Tu navegador tiene activado el movimiento reducido.');
      }
      page.scrollTop=0;
    }
    for (const name of ['Inicio','Estilos','Fondo y colores','Ventanas','Barra y dock','Pantalla']) button(nav,name,()=>select(name)).append(name);
    select('Inicio');
  }
  function menu(show) {
    if (show !== (!launcher.hidden && !launcher.inert)) transition(launcher,show);
    if (show) {
      if (!panel.hidden && !panel.inert) transition(panel,false);
      search.value='';
      search.oninput();
    }
    menuButton.setAttribute('aria-expanded',String(show));
  }
  function active() {
    let front;
    for (const win of windows.values()) {
      if (!win.hidden && !win.inert && (!front || +win.style.zIndex > +front.style.zIndex)) front = win;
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
    if (win.hidden || win.inert) transition(win,true);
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
  // Match quantum-theme's KWin Effect-scale and Wayfire zoom duration.
  let motionEnabled=true;
  const effects = new WeakMap();
  function transition(el,show,after) {
    const previous = effects.get(el);
    const from = previous ? getComputedStyle(el) : null;
    const small = {transform:'scale(.333333)',opacity:0};
    const normal = {transform:'scale(1)',opacity:1};
    const start = from ? {transform:from.transform,opacity:from.opacity} : show ? small : normal;
    previous?.cancel();
    effects.delete(el);
    el.inert = !show;
    if (show) el.hidden=false;
    function finish() {
      effects.delete(el);
      if (!show) el.hidden=true;
      after?.();
    }
    if (!motionEnabled || desk.classList.contains('saving') || !el.animate || reducedMotion.matches || desk.hidden || el.hidden) return finish();
    const effect=el.animate([start,show ? normal : small],{
      duration:380, easing:show?'cubic-bezier(.18,.75,.23,1)':'cubic-bezier(.55,0,.85,.55)'
    });
    effects.set(el,effect);
    effect.onfinish=()=>{if (effects.get(el)===effect) finish();};
  }
  function minimize(win) {
    transition(win,false,updateTasks);
    updateTasks();
  }
  function closeApp(id) {
    const win=windows.get(id);
    if (!win) return;
    windows.delete(id);
    transition(win,false,()=>win.remove());
    updateTasks();
  }
  function openApp(id) {
    menu(false);
    if (!panel.hidden && !panel.inert) transition(panel,false);
    let win = windows.get(id);
    if (!win) {
      win = document.createElement('article');
      win.hidden=true;
      win.dataset.app=id;
      win.setAttribute('aria-label',apps[id][0]);
      win.style.left = (6+windows.size*3)+'%';
      win.style.top = (3+windows.size*3)+'%';
      win.innerHTML = '<header><span></span></header><div class="app-body"></div>';
      const bar = win.firstChild;
      bar.firstChild.textContent = apps[id][0];
      button(bar,'Minimizar',()=>{minimize(win);}).append('−');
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
    if (id==='audio') syncProgress();
    if (id==='notes' && win.lastChild.dataset.document) {
      delete win.lastChild.dataset.document;
      notes(win.lastChild);
    }
    if (id==='settings' && win.dataset.theme!==String(current)) {
      win.dataset.theme=String(current);
      win.querySelector('.places button').click();
    }
    win.querySelector('textarea,input:not([type=range])')?.focus({preventScroll:true});
  }
  launcher.innerHTML = '<strong>QuantumBSD · Demo web</strong>';
  for (const id of Object.keys(apps)) {
    shortcut(launcher,id);
    const pin = button(tasks,apps[id][0],()=>{
      const win = windows.get(id);
      if (win && win === active()) {minimize(win);}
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
  const player = button(bar,'Música',()=>openApp('audio'));
  player.className = 'now-playing';
  bar.insertBefore(player,quick);
  function widget(name,label,action,html,parent=widgets) {
    const b = button(parent,label,action);
    b.className = name;
    b.innerHTML = html;
    return b;
  }
  function togglePanel(kind) {
    const hide = !panel.hidden && !panel.inert && panel.dataset.panel === kind;
    menu(false);
    transition(panel,!hide);
    if (hide) return;
    panel.dataset.panel = kind;
    panel.replaceChildren();
    const title = document.createElement('strong');
    title.textContent = kind==='controls' ? 'Centro de control' : new Date().toLocaleDateString('es',{month:'long',year:'numeric'});
    panel.append(title);
    widget('dismiss','Cerrar panel',()=>transition(panel,false),'×',panel);
    if (kind === 'calendar') {
      const month=document.createElement('div'), now=new Date();
      const cursor=new Date(now.getFullYear(),now.getMonth(),1);
      month.className='month';
      const navigation=document.createElement('div');
      navigation.className='month-nav';
      panel.append(navigation,month);
      function paintMonth() {
        title.textContent=cursor.toLocaleDateString('es',{month:'long',year:'numeric'});
        month.replaceChildren();
        for (const day of 'LMXJVSD') month.append(Object.assign(document.createElement('b'),{textContent:day}));
        for (let i=0;i<(cursor.getDay()+6)%7;i++) month.append(document.createElement('i'));
        const end=new Date(cursor.getFullYear(),cursor.getMonth()+1,0).getDate();
        for (let day=1;day<=end;day++) {
          const today=cursor.getMonth()===now.getMonth() && cursor.getFullYear()===now.getFullYear() && day===now.getDate();
          month.append(Object.assign(document.createElement(today?'mark':'span'),{textContent:day}));
        }
      }
      for (const [label,offset] of [['Mes anterior',-1],['Hoy',0],['Mes siguiente',1]]) {
        button(navigation,label,()=>{
          if (offset) cursor.setMonth(cursor.getMonth()+offset);
          else cursor.setFullYear(now.getFullYear(),now.getMonth(),1);
          paintMonth();
        }).append(offset<0?'‹':offset>0?'›':'Hoy');
      }
      paintMonth();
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
    for (const song of widgets.querySelectorAll('.song-name')) song.textContent = playing?'Lotus waters':'En pausa';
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
    widget('sticky-note','Notas',()=>openApp('notes'),'').textContent=note.slice(0,38)||'✎ Notas';
  }
  function materium() {
    widget('live-date','Calendario',()=>togglePanel('calendar'),'');
    widget('ambient','Música',()=>openApp('audio'),'<span class="track"></span><span class="song-name"></span>');
    widget('atmosphere','Clima de muestra',()=>openApp('weather'),'ATMÓSFERA / LOCAL<b>'+(fahrenheit?'75':'24')+'°　☀</b>Buenos Aires · Demo');
    widget('sun-clock','Calendario',()=>togglePanel('calendar'),'<i>☀</i><span class="live-time"></span>');
    widget('inir-menu','Aplicaciones',()=>menu(launcher.hidden || launcher.inert),'⠿');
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
        for (const win of windows.values()) {
          if (win.dataset.space===String(i)) focusWindow(win);
          else win.hidden=true;
        }
        updateTasks();
      },String(i),spaces);
      b.setAttribute('aria-pressed',String(i===Number(desk.dataset.space)));
    }
    widget('satellite radio','Música',()=>openApp('audio'),'<span class="track"></span> <span class="song-name"></span>');
    widget('satellite telemetry','Centro de control',()=>togglePanel('controls'),'<span>◉ Audio</span><span>◖))</span><span>☷ Controles</span><span>☼</span>');
    widget('orbit-menu','Aplicaciones',()=>menu(launcher.hidden || launcher.inert),'✦ Aplicaciones');
  }
  const shells = [winztum,materium,serpantium,caelestial,lunarium];
  const papers = new Map();
  const editor=desktopEditor({
    desk,widgets,button,openApp,windows,togglePanel,tick,syncTrack,
    temperature:()=>fahrenheit?'75°':'24°',
    hideWindows(){
      menu(false);
      panel.hidden=true;
      for (const win of windows.values()) if(!win.hidden && !win.inert) minimize(win);
    },
    showFiles(mode) {
      if (mode!=='Escritorio') {
        const folder=mode==='new-folder';
        const number=desktopFiles.filter(entry=>entry.folder===folder).length+1;
        const name=folder?'Nueva carpeta '+number:'Documento '+number+'.txt';
        const entry={name,folder,text:''};
        desktopFiles.push(entry);
        if (!folder) return editDocument(entry);
      }
      openApp('files');
      windows.get('files').lastChild.browse('Escritorio');
    },
    showSettings(page) {
      openApp('settings');
      windows.get('settings').querySelector('.places button[title="'+page+'"]').click();
    }
  });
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
    editor.restore();
    tick();
    syncTrack();
    desk.setAttribute('aria-label','Demo de '+dots.children[current].ariaLabel);
    for (const win of windows.values()) {win.dataset.space='1';win.hidden=true;}
    updateTasks();
    if ([0,2,3].includes(current)) {
      openApp('center');
      const centerWin=windows.get('center');
      centerWin.classList.remove('moved','full');
      centerWin.querySelector('.center-tabs button').click();
      const max=centerWin.querySelector('[data-action=max]');
      max.title='Maximizar';
      max.setAttribute('aria-label',max.title);
    }
    if (current===2) togglePanel('controls');
    if (current===3) menu(true);
    launcher.scrollTop=0;
  }
  desk.addEventListener('shellchange',()=>{if (!desk.hidden) renderShell();});
  menuButton.onclick = ()=>menu(launcher.hidden || launcher.inert);
  desk.addEventListener('pointerdown',e=>{
    if (tray.contains(e.target)) return;
    if (!launcher.contains(e.target) && !menuButton.contains(e.target) && !e.target.closest('.inir-menu,.orbit-menu')) menu(false);
    if (!panel.hidden && !panel.inert && !panel.contains(e.target) && !e.target.closest('.system-tray,.telemetry,.island,.sun-clock,.live-date,.aero-clock,.cael-dash') && !dateButton.contains(e.target)) transition(panel,false);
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
    editor.dismiss();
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
    if (!panel.hidden && !panel.inert) transition(panel,false);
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
