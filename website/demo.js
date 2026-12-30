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
    settings: ['Personalizar','#ff9dc6','M3 7h6m4 0h8M3 17h10m4 0h4 M9 4h4v6H9Z M13 14h4v6h-4Z',settings]
  };
  function button(parent,label,click,icon) {
    const b = document.createElement('button');
    b.title = label;
    b.setAttribute('aria-label',label);
    if (icon) b.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="'+apps[icon][1]+'" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"><path d="'+apps[icon][2]+'"/></svg>';
    b.onclick = click;
    parent.append(b);
    return b;
  }
  function shortcut(parent,id) {
    const b = button(parent,apps[id][0],()=>openApp(id),id);
    b.append(apps[id][0]);
    return b;
  }
  function grid(body) {
    const row = document.createElement('div');
    row.className = 'grid';
    body.append(row);
    return row;
  }
  function center(body) {
    body.innerHTML = '<strong>QuantumBSD 2.9 · Pulsar</strong><p>Demo web · Los cambios duran hasta que recargues la página.</p>';
    const row = grid(body);
    for (const id of Object.keys(apps).slice(1)) shortcut(row,id);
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
      desk.style.removeProperty('--paper');
      showDesktop(i);
    });
    body.append('Fondo');
    const row = grid(body);
    for (const [name,file] of [['Cordillera','cordillera.jpg'],['Ondas','ondas.jpg'],['Laguna','laguna.webp']]) {
      const b = button(row,name,()=>desk.style.setProperty('--paper','url(assets/'+file+')'));
      const image = new Image();
      image.src = 'assets/'+file;
      image.alt = '';
      b.append(image,name);
    }
  }

  function menu(show) {
    launcher.hidden = !show;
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
  for (const id of ['center','files','notes']) shortcut(workspace,id).className='shortcut';
  const clock = document.createElement('div');
  clock.className = 'desktop-clock';
  workspace.append(clock);
  function tick() {
    const now = new Date();
    const time = now.toLocaleTimeString('es',{hour:'2-digit',minute:'2-digit'});
    desk.querySelector('time').textContent = time;
    clock.innerHTML = time+'<small>'+now.toLocaleDateString('es',{weekday:'long',day:'numeric',month:'long'})+'</small>';
  }
  menuButton.onclick = ()=>menu(launcher.hidden);
  desk.addEventListener('pointerdown',e=>{
    if (!launcher.contains(e.target) && !menuButton.contains(e.target)) menu(false);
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
    if (!launcher.hidden) menu(false);
    else if (active()) closeApp([...windows].find(([,win])=>win===active())[0]);
    else if (expanded.open) enlarge(false);
    else exit();
  };
  enter.onclick = event=>{
    if (event.detail && swiped) return;
    enter.hidden=true;
    desk.hidden=false;
    tick();
    clockTimer=setInterval(tick,10000);
    menuButton.focus({preventScroll:true});
  };
  enter.hidden=false;
})();
