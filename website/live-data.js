// Live weather and optional loopback metrics for the website only.
function liveData(desk) {
  const all=selector=>desk.querySelectorAll(selector);
  const text=(parent,tag,value)=>{
    const child=document.createElement(tag);
    child.textContent=value;
    parent.append(child);
    return child;
  };
  const finite=Number.isFinite;
  const number=(value,suffix='')=>finite(value)?Math.round(value)+suffix:'—';
  let imperial=false, place, report, fetched=0, status='', request=0, loading=false;
  const temp=value=>finite(value)?number(imperial?value*1.8+32:value,'°'):'—';
  function conditions(code,day) {
    if (!finite(code)) return ['·','Sin información'];
    if (code===0) return [day?'☀':'☾','Despejado'];
    if (code<=2) return [day?'⛅':'☁','Parcialmente nublado'];
    if (code===3) return ['☁','Nublado'];
    if (code<=48) return ['≋','Niebla'];
    if (code<=57) return ['☂','Llovizna'];
    if (code>=95) return ['ϟ','Tormenta'];
    if ((code>=71 && code<=77)||code>=85) return ['❄','Nieve'];
    return ['☂','Lluvia'];
  }
  async function json(url,options={},timeout=12000) {
    const controller=new AbortController();
    const timer=setTimeout(()=>controller.abort(),timeout);
    try {
      const response=await fetch(url,{credentials:'omit',referrerPolicy:'no-referrer',cache:'no-store',
        redirect:'error',signal:controller.signal,...options});
      if (!response.ok) throw Error(response.status);
      return await response.json();
    } finally {clearTimeout(timer);}
  }
  function paintBadges() {
    const current=report?.current;
    const label=current?(status.startsWith('Sin conexión')?'Sin conexión':place.name):loading?'Buscando…':'Usar ubicación';
    const glyph=current?conditions(current.weather_code,current.is_day)[0]:'◎';
    for (const node of all('.atmosphere,.q-weather')) {
      const stamp=[glyph,label,current && temp(current.temperature_2m)].join('|');
      if (node.dataset.weather===stamp) continue;
      node.dataset.weather=stamp;
      node.replaceChildren();
      if (node.classList.contains('atmosphere')) {
        node.append('ATMÓSFERA / LOCAL');
        text(node,'b',current?temp(current.temperature_2m)+' '+glyph:glyph);
        text(node,'small',label);
      } else {
        text(node,'span',glyph);
        const detail=text(node,'div','');
        text(detail,'b',current?temp(current.temperature_2m):'Clima');
        text(detail,'small',label);
      }
      node.setAttribute('aria-label','Clima · '+label);
    }
  }
  function paintWeather() {
    paintBadges();
    for (const body of all('[data-app="weather"] .app-body')) {
      const forecast=body.querySelector('.forecast');
      if (!forecast) continue;
      body.querySelector('.weather-status').textContent=status;
      body.querySelectorAll('[data-unit]').forEach((b,i)=>b.setAttribute('aria-pressed',String(!!i===imperial)));
      forecast.replaceChildren();
      if (!report) continue;
      const {current:c,hourly:h,daily:d}=report;
      const [glyph,description]=conditions(c.weather_code,c.is_day);
      forecast.innerHTML='<div class="conditions"></div><div class="metrics"></div><div class="forecast-columns"><section><b>Próximas horas</b><div class="hourly"></div></section><section><b>Próximos 7 días</b><div class="daily"></div></section></div>';
      const main=forecast.firstChild;
      text(main,'small',c.time.replace('T',' ')+' · hora local');
      text(main,'b',place.name);
      text(main,'span',glyph+' '+temp(c.temperature_2m)+(imperial?'F':'C'));
      main.append(description+' · Mín. '+temp(d.temperature_2m_min[0])+' · Máx. '+temp(d.temperature_2m_max[0]));
      const start=Math.max(0,h.time.findIndex(t=>t.slice(0,13)===c.time.slice(0,13)));
      for (const [name,value] of [['Sensación térmica',temp(c.apparent_temperature)],['Humedad',number(c.relative_humidity_2m,'%')],
          ['Viento',number(c.wind_speed_10m,' km/h')],['Prob. de lluvia',number(h.precipitation_probability[start],'%')]]) {
        text(text(forecast.children[1],'div',name),'b',value);
      }
      const hourly=forecast.querySelector('.hourly');
      h.time.slice(start,start+12).forEach((time,i)=>{
        const j=start+i;
        const item=text(hourly,'div',time.slice(11,16));
        text(item,'b',conditions(h.weather_code[j],h.is_day?.[j]??1)[0]+' '+temp(h.temperature_2m[j]));
        item.append(number(h.precipitation_probability[j],'%'));
      });
      const daily=forecast.querySelector('.daily');
      d.time.slice(0,7).forEach((date,i)=>{
        const row=text(daily,'div','');
        text(row,'span',i?new Date(date+'T12:00:00').toLocaleDateString('es',{weekday:'short'}):'Hoy');
        const lo=d.temperature_2m_min[i], hi=d.temperature_2m_max[i];
        row.append(number(d.precipitation_probability_max[i],'%')+' '+temp(lo));
        const bar=text(row,'meter','');
        bar.max=25;
        bar.value=hi-lo;
        row.append(temp(hi));
      });
    }
  }
  async function forecastFor(next) {
    const id=++request;
    if (place!==next) report=null;
    place=next;
    loading=true;
    status='Actualizando…';
    paintWeather();
    try {
      const params=new URLSearchParams({latitude:next.lat.toFixed(2),longitude:next.lon.toFixed(2),timezone:'auto',
        current:'temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day',
        hourly:'temperature_2m,precipitation_probability,weather_code,is_day',
        daily:'temperature_2m_min,temperature_2m_max,precipitation_probability_max'});
      const data=await json('https://api.open-meteo.com/v1/forecast?'+params);
      if (id!==request) return;
      if (!finite(data.current?.temperature_2m) || typeof data.current.time!=='string' ||
          !['time','temperature_2m','precipitation_probability','weather_code'].every(k=>data.hourly?.[k]?.length) ||
          !['time','temperature_2m_min','temperature_2m_max','precipitation_probability_max'].every(k=>data.daily?.[k]?.length)) throw Error();
      report=data;
      status='';
    } catch {
      if (id!==request) return;
      status=report?'Sin conexión. Se muestra el último pronóstico.':'No se pudo consultar el clima. Reintentá o buscá una ciudad.';
    }
    fetched=Date.now();
    loading=false;
    paintWeather();
  }
  function locate() {
    const id=++request;
    status='Esperando ubicación…';
    loading=true;
    paintWeather();
    const fail=error=>{
      if (id!==request) return;
      loading=false;
      status=error?.code===1?'Ubicación bloqueada. Permitila en el navegador o buscá una ciudad.':'Ubicación no disponible. Buscá una ciudad.';
      paintWeather();
    };
    if (!navigator.geolocation) return fail();
    navigator.geolocation.getCurrentPosition(({coords})=>{
      if (id!==request) return;
      forecastFor({name:'Mi ubicación',lat:+coords.latitude.toFixed(2),lon:+coords.longitude.toFixed(2)});
    },fail,{timeout:12000,maximumAge:300000,enableHighAccuracy:false});
  }
  function weather(body) {
    body.innerHTML='<div class="weather-tools"><button type="button">◎ Mi ubicación</button><small><a target="_blank" rel="noopener noreferrer" href="https://open-meteo.com/">Open-Meteo</a></small><button data-unit>°C</button><button data-unit>°F</button></div>'+
      '<form class="city-search"><input type="search" aria-label="Ciudad" placeholder="Buscar ciudad" required minlength="2" maxlength="80"><button>Buscar</button></form><div class="cities"></div>'+
      '<small class="weather-status" role="status"></small><div class="forecast"></div><small>Mi ubicación comparte coordenadas redondeadas con Open-Meteo.</small>';
    const results=body.querySelector('.cities');
    body.querySelector('button').onclick=()=>{results.replaceChildren();locate();};
    body.querySelectorAll('[data-unit]').forEach((b,i)=>b.onclick=()=>{imperial=!!i;paintWeather();});
    body.querySelector('form').onsubmit=async e=>{
      e.preventDefault();
      const id=++request;
      loading=false;
      results.replaceChildren();
      status='Buscando ciudad…';
      paintWeather();
      try {
        const query=new URLSearchParams({name:body.querySelector('input').value.trim(),language:'es',count:5});
        const data=await json('https://geocoding-api.open-meteo.com/v1/search?'+query);
        if (id!==request) return;
        status=data.results?.length?'Elegí una ciudad.':'No se encontró la ciudad.';
        for (const city of data.results||[]) {
          const b=text(results,'button',[city.name,city.admin1,city.country].filter(Boolean).join(' · '));
          b.onclick=()=>{results.replaceChildren();forecastFor({name:city.name,lat:city.latitude,lon:city.longitude});};
        }
      } catch {if (id===request) status='No se pudo buscar la ciudad. Intentá de nuevo.';}
      paintWeather();
    };
    paintWeather();
  }

  let code='', reading, pending=false, last=0, pcStatus='';
  const size=n=>(n/1073741824).toFixed(1)+' GiB';
  function paintPC() {
    const rows=reading?[['CPU',reading.cpu],['RAM',100*reading.used/reading.ram],['Disco',100*reading.occupied/reading.disk]]:[];
    for(const node of all('.q-sysmon,.pc-readings')) {
      if (node.dataset.reading===pcStatus) continue;
      node.dataset.reading=pcStatus;
      node.replaceChildren();
      const small=node.classList.contains('q-sysmon');
      if (small) text(node,'small','Uso del PC');
      if (!reading) {
        if (navigator.hardwareConcurrency) text(node,'span',navigator.hardwareConcurrency+' hilos visibles');
        if (navigator.deviceMemory && !small) text(node,'span','RAM estimada por el navegador: '+navigator.deviceMemory+' GiB (puede estar limitada)');
        text(node,'b',code?'Conectando…':small?'Conectar monitor':'Uso total no disponible');
        continue;
      }
      for (const [name,pct] of rows) {
        const row=text(node,'span',name);
        text(row,'b',number(pct,' %'));
        text(node,'i','').style.setProperty('--level',pct+'%');
      }
      if (!small) {
        text(node,'p','RAM usada: '+size(reading.used)+' de '+size(reading.ram));
        text(node,'p','Disco del sistema: '+size(reading.occupied)+' de '+size(reading.disk));
      }
    }
    for (const el of all('.pc-link')) {
      el.querySelector('form').hidden=!!code;
      el.querySelector('.pc-stop').hidden=!code;
      el.querySelector('output').textContent=pcStatus;
    }
  }
  async function poll() {
    if (!code || pending || document.hidden || desk.hidden || !desk.querySelector('.q-sysmon,article:not([hidden]) .pc-link')) return;
    const session=code;
    const [port,key]=session.split(':');
    pending=true;
    try {
      const data=await json('http://127.0.0.1:'+port+'/metrics',{headers:{Authorization:'Bearer '+key}},reading?5000:25000);
      if (code!==session) return;
      if (!['cpu','used','ram','occupied','disk'].every(k=>finite(data?.[k]))||data.disk<=0||data.ram<=0) throw Error();
      reading=data;
      pcStatus='Conectado · '+new Date().toLocaleTimeString();
    } catch {
      if (code!==session) return;
      code='';
      reading=null;
      pcStatus='Sin conexión. Revisá el código, el monitor y el permiso de red local.';
    } finally {
      pending=false;
      last=Date.now();
      paintPC();
    }
  }
  function system(page) {
    const box=text(page,'div','');
    box.className='pc-link';
    box.innerHTML='<h3>Uso del PC</h3><div class="pc-readings"></div><output role="status"></output>'+
      '<form><a href="monitor.py.txt" download="QuantumBSD-monitor.py">Descargar monitor local</a>'+
      '<p>Ejecutá <code>python3 QuantumBSD-monitor.py</code> en tu PC. Pegá el código y permití el acceso a la red local. En Linux y FreeBSD alcanza con Python 3. En otros sistemas se requiere psutil.</p>'+
      '<input type="password" autocomplete="off" aria-label="Código privado" placeholder="Código privado" required maxlength="38"><button>Conectar</button></form>'+
      '<button class="pc-stop" hidden>Desconectar</button><small>Las lecturas quedan en este navegador. Ctrl+C detiene el monitor.</small>';
    box.querySelector('form').onsubmit=e=>{
      e.preventDefault();
      const input=box.querySelector('input');
      const value=input.value.trim();
      if (!/^[1-9]\d{3,4}:[a-f0-9]{32}$/.test(value)||Number(value.split(':')[0])>65535) {
        pcStatus='Código incorrecto. Copiá la línea completa del monitor.';
      } else {
        code=value;
        input.value='';
        pcStatus='Esperando conexión local…';
        poll();
      }
      paintPC();
    };
    box.querySelector('.pc-stop').onclick=()=>{reading=null;code='';pcStatus='Desconectado';paintPC();};
    paintPC();
  }
  function refresh() {
    if (desk.hidden || document.hidden) return;
    paintBadges();
    paintPC();
    if (!loading && place && Date.now()-fetched>900000) forecastFor(place);
    if (code && Date.now()-last>2000) poll();
  }
  document.addEventListener('visibilitychange',refresh);
  return {weather,system,refresh,poll,locate,needsLocation:()=>!place&&!loading};
}
