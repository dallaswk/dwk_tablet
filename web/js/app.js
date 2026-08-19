/* dwk_tablet - interfaz de administracion
   Vanilla JS: sin build, sin dependencias externas. */

const RESOURCE = 'dwk_tablet';
const BATCH = 96; // tarjetas por lote en las listas largas

const S = {
    open: false,
    perms: {},
    aces: {},
    self: { name: '-', source: 0 },
    state: {},
    catalog: null,
    groups: { jobs: [], gangs: [] },
    players: [],
    info: {},
    view: 'dashboard',
    search: '',
    category: null,
    filter: 'all',
    target: null,      // destinatario de items: null = yo
    selected: null,    // jugador abierto en el drawer
    rendered: 0,
    pageSize: BATCH, // cuantas tarjetas mostrar: crece con "Mostrar mas" y
                     // sobrevive a los refrescos periodicos de la vista
    pending: [],
    resources: [],
    resFilter: 'all',
    pedGroup: null,
    robberies: [],
    bmx: null,
    economy: null,
    societies: null,
    perms2: null,
    logs: [],
};

/* --------------------------------------------------------------- utilidades */

const $ = (sel) => document.querySelector(sel);
const el = (id) => document.getElementById(id);

function esc(value) {
    return String(value ?? '').replace(/[&<>"']/g, (c) => (
        { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]
    ));
}

function icon(name, cls = 'ico') {
    return `<svg class="${cls}"><use href="#i-${name}"/></svg>`;
}

function money(value) {
    return '$' + Number(value || 0).toLocaleString('es-ES');
}

function weightLabel(grams) {
    const g = Number(grams || 0);
    return g >= 1000 ? (g / 1000).toFixed(2).replace(/\.00$/, '') + ' kg' : g + ' g';
}

async function post(name, data = {}) {
    try {
        const res = await fetch(`https://${RESOURCE}/${name}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data),
        });
        return await res.json();
    } catch (err) {
        console.error(`[dwk_tablet] fallo el callback ${name}`, err);
        return { ok: false };
    }
}

function can(action) {
    return !!S.perms[action]; // truthy, no igualdad estricta: por si el valor llega como 1/0
}

/* --------------------------------------------------------------- modal */

let modalResolve = null;

function askModal({ title, desc = '', fields = [], confirm = 'Confirmar', danger = false }) {
    el('modal-title').textContent = title;
    el('modal-desc').textContent = desc;
    el('modal-desc').classList.toggle('hidden', !desc);

    el('modal-fields').innerHTML = fields.map((f) => {
        const id = `f-${f.name}`;
        if (f.type === 'select') {
            const options = f.options.map((o) => {
                const value = typeof o === 'object' ? o.value : o;
                const label = typeof o === 'object' ? o.label : o;
                const sel = String(value) === String(f.value) ? ' selected' : '';
                return `<option value="${esc(value)}"${sel}>${esc(label)}</option>`;
            }).join('');
            return `<div class="field"><label for="${id}">${esc(f.label)}</label><select id="${id}">${options}</select></div>`;
        }
        if (f.type === 'textarea') {
            return `<div class="field"><label for="${id}">${esc(f.label)}</label><textarea id="${id}" placeholder="${esc(f.placeholder || '')}">${esc(f.value || '')}</textarea></div>`;
        }
        return `<div class="field"><label for="${id}">${esc(f.label)}</label>
            <input id="${id}" type="${f.type || 'text'}" value="${esc(f.value ?? '')}"
                placeholder="${esc(f.placeholder || '')}" ${f.min !== undefined ? `min="${f.min}"` : ''} ${f.max !== undefined ? `max="${f.max}"` : ''}></div>`;
    }).join('');

    const confirmBtn = el('modal-confirm');
    confirmBtn.textContent = confirm;
    confirmBtn.className = danger ? 'btn danger' : 'btn primary';

    el('modal').classList.remove('hidden');
    const first = el('modal-fields').querySelector('input, select, textarea');
    if (first) setTimeout(() => first.focus(), 30);

    return new Promise((resolve) => { modalResolve = resolve; });
}

function closeModal(result) {
    el('modal').classList.add('hidden');
    if (modalResolve) { modalResolve(result); modalResolve = null; }
}

el('modal-form').addEventListener('submit', (e) => {
    e.preventDefault();
    const values = {};
    el('modal-fields').querySelectorAll('input, select, textarea').forEach((input) => {
        values[input.id.slice(2)] = input.value;
    });
    closeModal(values);
});

el('modal-cancel').addEventListener('click', () => closeModal(null));

/* --------------------------------------------------------------- apps */

const APPS = [
    { id: 'dashboard', label: 'Panel', icon: 'grid', title: 'Panel de control', sub: 'Estado del servidor y accesos rapidos' },
    { id: 'players', label: 'Jugadores', icon: 'users', title: 'Jugadores', sub: 'Gestion de los jugadores conectados', search: 'Buscar por nombre, ID o ciudadano...' },
    { id: 'vehicles', label: 'Vehiculos', icon: 'car', title: 'Vehiculos', sub: 'Spawn por categorias', search: 'Buscar vehiculo o modelo...', perm: 'spawnVehicle' },
    { id: 'weapons', label: 'Armas', icon: 'gun', title: 'Armas', sub: 'Todas las armas del inventario', search: 'Buscar arma...', perm: 'giveWeapon' },
    { id: 'ammo', label: 'Municion', icon: 'ammo', title: 'Municion', sub: 'Cartuchos y cargas', search: 'Buscar municion...', perm: 'giveAmmo' },
    { id: 'items', label: 'Items', icon: 'box', title: 'Items', sub: 'Catalogo completo de ox_inventory', search: 'Buscar item por nombre o etiqueta...' },
    { id: 'world', label: 'Mundo', icon: 'globe', title: 'Mundo', sub: 'Clima, hora, anuncios y teletransportes' },
    { id: 'peds', label: 'Apariencia', icon: 'face', title: 'Apariencia y peds', sub: 'Menu de illenium y cambio de modelo', search: 'Buscar ped o modelo...', perm: 'setPed' },
    { id: 'economy', label: 'Economia', icon: 'bank', title: 'Economia', sub: 'Dinero de los jugadores y cuentas de sociedad', search: 'Buscar jugador...', perm: 'economy' },
    { id: 'permissions', label: 'Permisos', icon: 'key', title: 'Permisos', sub: 'Grupos ACE de los administradores', perm: 'permissions' },
    { id: 'heists', label: 'Robos', icon: 'mask', title: 'Robos', sub: 'Recursos de [robos] y su configuracion', perm: 'robberies' },
    { id: 'resources', label: 'Recursos', icon: 'server', title: 'Recursos del servidor', sub: 'Estado, refresh, start, stop y restart', search: 'Buscar recurso...', perm: 'resources' },
    { id: 'self', label: 'Herramientas', icon: 'user-cog', title: 'Herramientas de admin', sub: 'Modo administrador y vehiculo actual' },
    { id: 'logs', label: 'Historial', icon: 'list', title: 'Historial de la tablet', sub: 'Lo que se ha hecho en esta sesion', search: 'Filtrar historial...', perm: 'logs' },
];

function locked(app) {
    return !!app.perm && !can(app.perm);
}

function renderApps() {
    el('apps').innerHTML = APPS.map((app) => {
        const isLocked = locked(app);
        let tail = '';

        if (isLocked) {
            tail = icon('lock');
        } else if (app.id === 'players') {
            tail = `<span class="count">${S.players.length}</span>`;
        } else if (S.catalog && ['items', 'weapons', 'ammo'].includes(app.id)) {
            tail = `<span class="count">${S.catalog[app.id].length}</span>`;
        }

        return `<button class="app ${S.view === app.id ? 'active' : ''} ${isLocked ? 'locked' : ''}"
            data-app="${app.id}" title="${isLocked ? 'Requiere el ACE ' + esc(S.aces[app.perm] || app.perm) : ''}">
            ${icon(app.icon)} <span>${esc(app.label)}</span>${tail}
        </button>`;
    }).join('');

    el('apps').querySelectorAll('.app').forEach((btn) => {
        btn.addEventListener('click', () => setView(btn.dataset.app));
    });
}

function setView(id) {
    const app = APPS.find((a) => a.id === id) || APPS[0];
    S.view = app.id;
    S.search = '';
    S.rendered = 0;
    S.pageSize = BATCH;
    S.filter = 'all';

    el('view-title').textContent = app.title;
    el('view-sub').textContent = app.sub;
    el('search').value = '';
    el('search').placeholder = app.search || 'Buscar...';
    el('search-wrap').classList.toggle('hidden', !app.search);

    renderApps();
    render(true);

    // Estas listas se piden al servidor solo al entrar en su app
    if (app.id === 'resources') loadResources();
    if (app.id === 'heists') loadRobberies();
    if (app.id === 'economy') loadEconomy();
    if (app.id === 'permissions') loadPermissions();
    if (app.id === 'logs') loadLogs();
}

async function loadEconomy() {
    const res = await post('getEconomy');
    S.economy = res.economy || null;

    if (can('societies')) {
        const soc = await post('getSocieties');
        S.societies = soc.societies || null;
    }

    if (S.view === 'economy') render();
}

async function loadPermissions() {
    const res = await post('getPermissions');
    S.perms2 = res.permissions || null;
    if (S.view === 'permissions') render();
}

async function loadLogs() {
    const res = await post('getLogs');
    S.logs = res.logs || [];
    if (S.view === 'logs') render();
}

async function loadRobberies() {
    const res = await post('getRobberyResources');
    S.robberies = res.resources || [];

    const bmx = S.robberies.find((r) => r.name === 'dwk_bmx_robbery' && r.state === 'started');
    S.bmx = bmx ? (await post('bmxData')) : null;

    if (S.view === 'heists') render();
}

async function loadResources() {
    const res = await post('getResources');
    S.resources = res.resources || [];
    if (S.view === 'resources') render();
}

/* --------------------------------------------------------------- render */

function render(resetScroll = false) {
    const view = el('view');
    // Los refrescos periodicos (lista de jugadores, info del servidor) llaman
    // a render() cada pocos segundos aunque el admin este leyendo una lista
    // larga (items, armas...). Sin esto, el scroll volvia al inicio solo.
    const previousScroll = view.scrollTop;

    const app = APPS.find((a) => a.id === S.view);
    if (app && locked(app)) {
        view.innerHTML = viewLocked(app);
        view.scrollTop = 0;
        return;
    }

    switch (S.view) {
        case 'dashboard': view.innerHTML = viewDashboard(); break;
        case 'players': view.innerHTML = viewPlayers(); break;
        case 'vehicles': view.innerHTML = viewVehicles(); break;
        case 'weapons': view.innerHTML = viewCatalog('weapons'); break;
        case 'ammo': view.innerHTML = viewCatalog('ammo'); break;
        case 'items': view.innerHTML = viewCatalog('items'); break;
        case 'world': view.innerHTML = viewWorld(); break;
        case 'peds': view.innerHTML = viewPeds(); break;
        case 'economy': view.innerHTML = viewEconomy(); break;
        case 'permissions': view.innerHTML = viewPermissions(); break;
        case 'logs': view.innerHTML = viewLogs(); break;
        case 'heists': view.innerHTML = viewHeists(); break;
        case 'resources': view.innerHTML = viewResources(); break;
        case 'self': view.innerHTML = viewSelf(); break;
    }

    view.scrollTop = resetScroll ? 0 : previousScroll;
}

function viewLocked(app) {
    const ace = S.aces[app.perm] || app.perm;
    return `<div class="locked-view">
        <svg><use href="#i-lock"/></svg>
        <h2>${esc(app.title)} esta bloqueado</h2>
        <p>Esta seccion necesita el permiso <code>${esc(app.perm)}</code>, que en la
        configuracion actual exige el ACE <code>${esc(ace)}</code>. Tu cuenta no lo tiene.</p>
        <p>Concedelo en el <code>server.cfg</code> con
        <code>add_ace group.${esc(ace)} ${esc(ace)} allow</code> y anade tu identificador a ese grupo,
        o baja el nivel exigido en <code>dwk_tablet/config/shared.lua</code>
        (<code>Config.perms.${esc(app.perm)}</code>).</p>
        <p>Recuerda que tras cambiar ACEs hay que reconectar, y que <code>/optin</code> sigue siendo necesario.</p>
    </div>`;
}

/* ---- panel ---- */

function viewDashboard() {
    const i = S.info;
    const dead = S.players.filter((p) => p.dead).length;
    const onDuty = S.players.filter((p) => p.onDuty).length;
    const uptime = i.uptime ? `${Math.floor(i.uptime / 3600)}h ${Math.floor((i.uptime % 3600) / 60)}m` : '-';

    const quick = [
        can('revive') ? { action: 'selfRevive', label: 'Revivirme', icon: 'heart', cls: 'good' } : null,
        can('heal') ? { action: 'selfHeal', label: 'Curarme', icon: 'heart', cls: 'good' } : null,
        { action: 'noclip', label: 'Noclip', icon: 'move', cls: S.state.noclip ? 'on' : '' },
        { action: 'godmode', label: 'God mode', icon: 'shield', cls: S.state.godmode ? 'on' : '' },
        { action: 'invisible', label: 'Invisible', icon: 'ghost', cls: S.state.invisible ? 'on' : '' },
        { action: 'waypoint', label: 'Ir al marcador', icon: 'pin', cls: '' },
        { action: 'names', label: 'Nombres', icon: 'eye', cls: S.state.names ? 'on' : '' },
        { action: 'copyCoords', label: 'Copiar coords', icon: 'copy', cls: '' },
    ].filter(Boolean);

    return `
    <div class="grid stats">
        ${stat('users', 'Jugadores', `${i.players ?? 0}<span style="font-size:14px;color:var(--dim)"> / ${i.maxPlayers ?? '-'}</span>`, `${onDuty} de servicio`)}
        ${stat('alert', 'Heridos', dead, dead ? 'necesitan atencion' : 'ninguno')}
        ${stat('clock', 'Hora del juego', i.gameTime ?? '-', `real ${i.realTime ? i.realTime.split(' ')[1] : '-'}`)}
        ${stat('snow', 'Clima', i.weather ?? '-', i.blackout ? 'apagon activo' : 'red electrica ok')}
    </div>

    <div class="section-title">Accesos rapidos</div>
    <div class="row">
        ${quick.map((q) => `<button class="btn ${q.cls}" data-quick="${q.action}">${icon(q.icon)} ${esc(q.label)}</button>`).join('')}
    </div>

    <div class="section-title">Tus permisos</div>
    <div class="chips">
        ${Object.keys(S.aces).sort().map((action) => `
            <span class="perm-chip ${can(action) ? 'yes' : 'no'}">
                ${icon(can(action) ? 'check' : 'lock')} ${esc(action)}
                <span style="opacity:.6">${esc(S.aces[action])}</span>
            </span>`).join('')}
    </div>

    <div class="section-title">Servidor</div>
    <div class="grid cards">
        <div class="card">
            <h3>${esc(i.hostname ?? '-')}</h3>
            <p>Uptime ${uptime}</p>
        </div>
        <div class="card">
            <h3>qbx_core ${esc(i.coreVersion ?? '-')}</h3>
            <p>Framework Qbox + ox_inventory</p>
        </div>
        <div class="card">
            <h3>${S.catalog ? S.catalog.items.length + S.catalog.weapons.length + S.catalog.ammo.length + S.catalog.components.length : 0} items</h3>
            <p>${S.catalog ? S.catalog.weapons.length : 0} armas, ${S.catalog ? S.catalog.ammo.length : 0} municiones</p>
        </div>
        <div class="card">
            <h3>${S.catalog ? S.catalog.vehicleCategories.reduce((n, c) => n + c.count, 0) : 0} vehiculos</h3>
            <p>${S.catalog ? S.catalog.vehicleCategories.length : 0} categorias</p>
        </div>
    </div>`;
}

function stat(ico, label, value, hint) {
    return `<div class="card stat">
        <div class="label">${icon(ico)} ${esc(label)}</div>
        <div class="value">${value}</div>
        <div class="hint">${esc(hint)}</div>
    </div>`;
}

/* ---- jugadores ---- */

function viewPlayers() {
    const q = S.search.toLowerCase();
    const list = S.players.filter((p) => !q
        || String(p.id) === q
        || p.name.toLowerCase().includes(q)
        || `${p.firstname} ${p.lastname}`.toLowerCase().includes(q)
        || (p.citizenid || '').toLowerCase().includes(q)
        || (p.job || '').toLowerCase().includes(q));

    if (!list.length) return `<div class="empty">No hay jugadores que coincidan.</div>`;

    return `<div class="player-list">${list.map(playerRow).join('')}</div>`;
}

function playerRow(p) {
    const initials = ((p.firstname || p.name)[0] || '?').toUpperCase();
    const hp = Math.max(0, Math.min(100, Math.round(((p.health - 100) / 100) * 100)));

    return `<div class="player" data-player="${p.id}">
        <div class="avatar">${esc(initials)}</div>
        <div class="player-main">
            <div class="name">
                <span class="tag">${p.id}</span>
                ${esc(p.firstname || p.name)} ${esc(p.lastname || '')}
                ${p.dead ? '<span class="tag bad">herido</span>' : ''}
                ${p.onDuty ? '<span class="tag ok">servicio</span>' : ''}
                ${p.bucket ? `<span class="tag warn">bucket ${p.bucket}</span>` : ''}
            </div>
            <div class="meta">
                <span>${esc(p.name)}</span>
                <span>${esc(p.job)}${p.grade ? ' · ' + esc(p.grade) : ''}</span>
                ${p.gang ? `<span>${esc(p.gang)}</span>` : ''}
                <span>${money(p.cash)} / ${money(p.bank)}</span>
                <span>${p.ping} ms</span>
                ${p.inVehicle ? '<span>en vehiculo</span>' : ''}
            </div>
        </div>
        <div class="player-bars">
            <div class="bar hp"><i style="width:${hp}%"></i></div>
            <div class="bar ap"><i style="width:${Math.round(p.armour)}%"></i></div>
        </div>
    </div>`;
}

/* ---- vehiculos ---- */

function viewVehicles() {
    const cats = S.catalog.vehicleCategories;
    const q = S.search.toLowerCase();

    let vehicles = [];
    if (q) {
        cats.forEach((c) => c.vehicles.forEach((v) => vehicles.push({ ...v, category: c.label })));
        vehicles = vehicles.filter((v) => v.name.toLowerCase().includes(q)
            || v.model.toLowerCase().includes(q)
            || (v.brand || '').toLowerCase().includes(q));
    } else {
        const cat = cats.find((c) => c.id === S.category) || cats[0];
        S.category = cat.id;
        vehicles = cat.vehicles.map((v) => ({ ...v, category: cat.label }));
    }

    const chips = cats.map((c) => `<button class="chip ${!q && S.category === c.id ? 'active' : ''}" data-cat="${c.id}">
        ${esc(c.label)} <span style="opacity:.55">${c.count}</span></button>`).join('');

    S.pending = vehicles;
    S.rendered = Math.min(S.pageSize, vehicles.length);

    return `<div class="chips">${chips}</div>
        <div class="section-title">${q ? `${vehicles.length} resultados` : 'Modelos'}</div>
        <div class="grid cards" id="list">${vehicles.slice(0, S.rendered).map(vehicleTile).join('')}</div>
        ${moreButton(vehicles.length)}`;
}

function vehicleTile(v) {
    return `<button class="tile" data-vehicle="${esc(v.model)}">
        ${thumb(`img/vehicles/${v.model}.png`, 'car')}
        <div class="name">${esc(v.name)}</div>
        <div class="sub">${esc(v.model)}${v.brand ? ' · ' + esc(v.brand) : ''}</div>
        <div class="foot"><span class="tag">${esc(v.type || '')}</span><span class="tag">${money(v.price)}</span></div>
    </button>`;
}

/* ---- armas / municion / items ---- */

function viewCatalog(kind) {
    const q = S.search.toLowerCase();
    let list = S.catalog[kind];

    if (kind === 'weapons') {
        if (S.filter === 'melee') list = list.filter((w) => w.melee);
        else if (S.filter === 'throwable') list = list.filter((w) => w.throwable);
        else if (S.filter === 'firearm') list = list.filter((w) => !!w.ammoname);
    } else if (kind === 'items' && S.filter === 'components') {
        list = S.catalog.components;
    }

    list = list.filter((i) => !q || i.label.toLowerCase().includes(q) || i.name.toLowerCase().includes(q));

    let chips = '';
    if (kind === 'weapons') {
        chips = filterChips([
            { id: 'all', label: `Todas (${S.catalog.weapons.length})` },
            { id: 'firearm', label: 'De fuego' },
            { id: 'melee', label: 'Cuerpo a cuerpo' },
            { id: 'throwable', label: 'Arrojadizas' },
        ]);
    } else if (kind === 'items') {
        chips = filterChips([
            { id: 'all', label: `Items (${S.catalog.items.length})` },
            { id: 'components', label: `Componentes (${S.catalog.components.length})` },
        ]);
    }

    const targetBar = kind === 'items' || kind === 'weapons' || kind === 'ammo' ? targetSelector() : '';

    if (!list.length) return `${chips}${targetBar}<div class="empty">Nada que coincida con la busqueda.</div>`;

    S.pending = list;
    S.rendered = Math.min(S.pageSize, list.length);

    const tile = kind === 'weapons' ? weaponTile : (kind === 'ammo' ? ammoTile : itemTile);

    return `${chips}${targetBar}
        <div class="section-title">${list.length} resultados</div>
        <div class="grid cards" id="list">${list.slice(0, S.rendered).map(tile).join('')}</div>
        ${moreButton(list.length)}`;
}

function filterChips(options) {
    return `<div class="chips">${options.map((o) => `
        <button class="chip ${S.filter === o.id ? 'active' : ''}" data-filter="${o.id}">${esc(o.label)}</button>`).join('')}</div>`;
}

function targetSelector() {
    const current = S.target ? S.players.find((p) => p.id === S.target) : null;
    return `<div class="row" style="margin-top:12px">
        <span style="font-size:11.5px;color:var(--dim);text-transform:uppercase;letter-spacing:.7px">Entregar a</span>
        <button class="chip ${!S.target ? 'active' : ''}" data-target="self">Mi mismo</button>
        ${S.players.filter((p) => p.id !== S.self.source).map((p) => `
            <button class="chip ${S.target === p.id ? 'active' : ''}" data-target="${p.id}">
                ${p.id} · ${esc(p.firstname || p.name)}</button>`).join('')}
        ${current ? `<span class="tag warn">los items iran a ${esc(current.firstname || current.name)}</span>` : ''}
    </div>`;
}

function thumb(src, fallback = 'box') {
    return `<div class="thumb">
        <svg class="ph"><use href="#i-${fallback}"/></svg>
        <img src="${esc(src)}" alt="" loading="lazy" onerror="this.remove()">
    </div>`;
}

function weaponTile(w) {
    const kind = w.throwable ? 'Arrojadiza' : (w.ammoname ? 'De fuego' : 'Melee');
    return `<button class="tile" data-weapon="${esc(w.name)}">
        ${thumb(w.image, 'gun')}
        <div class="name">${esc(w.label)}</div>
        <div class="sub">${esc(w.name)}</div>
        <div class="foot">
            <span class="tag">${kind}</span>
            <span class="tag">${weightLabel(w.weight)}</span>
        </div>
        ${w.ammoname ? `<div class="sub" style="color:var(--dim)">municion: ${esc(w.ammoname)}</div>` : ''}
    </button>`;
}

function ammoTile(a) {
    return `<div class="tile" style="cursor:default">
        ${thumb(a.image, 'ammo')}
        <div class="name">${esc(a.label)}</div>
        <div class="sub">${esc(a.name)}</div>
        <div class="qty">
            ${S.catalog.ammoAmounts.map((n) => `<button data-ammo="${esc(a.name)}" data-count="${n}">${n}</button>`).join('')}
            <button data-ammo="${esc(a.name)}" data-count="ask">···</button>
        </div>
    </div>`;
}

function itemTile(i) {
    return `<div class="tile" style="cursor:default">
        ${thumb(i.image, 'box')}
        <div class="name">${esc(i.label)}</div>
        <div class="sub">${esc(i.name)}</div>
        <div class="foot">
            <span class="tag">${weightLabel(i.weight)}</span>
            ${i.stack ? '' : '<span class="tag warn">no apilable</span>'}
            ${i.degrade ? `<span class="tag">caduca ${i.degrade}m</span>` : ''}
        </div>
        ${i.description ? `<div class="sub" style="color:var(--dim)">${esc(i.description)}</div>` : ''}
        ${can('giveItem') ? `<div class="qty">
            ${S.catalog.itemAmounts.map((n) => `<button data-item="${esc(i.name)}" data-count="${n}">${n}</button>`).join('')}
            <button data-item="${esc(i.name)}" data-count="ask">···</button>
        </div>` : ''}
    </div>`;
}

function moreButton(total) {
    if (S.rendered >= total) return '';
    return `<div class="more"><button class="btn" id="btn-more">Mostrar mas (${total - S.rendered} restantes)</button></div>`;
}

/* ---- mundo ---- */

function viewWorld() {
    const i = S.info;

    return `
    <div class="section-title">${icon('clock')} Hora ${i.gameTime ? `· ahora ${esc(i.gameTime)}` : ''}</div>
    <div class="row">
        ${can('time') ? S.catalog.times.map((t) => `<button class="btn" data-time="${t.hour}">${esc(t.label)} · ${String(t.hour).padStart(2, '0')}:00</button>`).join('')
            + `<button class="btn ghost" data-time="ask">Hora exacta...</button>` : '<span class="empty">Sin permiso para cambiar la hora.</span>'}
    </div>

    <div class="section-title">${icon('snow')} Clima ${i.weather ? `· ahora ${esc(i.weather)}` : ''}</div>
    <div class="row">
        ${can('weather') ? S.catalog.weathers.map((w) => `<button class="btn ${i.weather === w.id ? 'on' : ''}" data-weather="${esc(w.id)}">${esc(w.label)}</button>`).join('')
            + `<button class="btn ${i.blackout ? 'on' : 'warn'}" data-blackout="1">${icon('zap')} Apagon</button>` : '<span class="empty">Sin permiso para cambiar el clima.</span>'}
    </div>

    <div class="section-title">${icon('megaphone')} Anuncio global</div>
    <div class="row">
        ${can('announce') ? `<button class="btn primary" id="btn-announce">${icon('megaphone')} Escribir anuncio</button>`
            : '<span class="empty">Sin permiso para anunciar.</span>'}
    </div>

    <div class="section-title">${icon('pin')} Teletransportes</div>
    <div class="grid cards-sm">
        ${S.catalog.teleports.map((t, idx) => `<button class="tile" data-tp="${idx}" style="gap:6px">
            <div class="name">${icon('pin')} ${esc(t.label)}</div>
            <div class="sub">${t.coords.x.toFixed(0)}, ${t.coords.y.toFixed(0)}, ${t.coords.z.toFixed(0)}</div>
        </button>`).join('')}
        <button class="tile" data-tp="waypoint" style="gap:6px">
            <div class="name">${icon('move')} Marcador del mapa</div>
            <div class="sub">te lleva a tu waypoint</div>
        </button>
        <button class="tile" data-tp="coords" style="gap:6px">
            <div class="name">${icon('move')} Coordenadas...</div>
            <div class="sub">introducir x, y, z</div>
        </button>
    </div>

    <div class="section-title">${icon('building')} Interiores y MLOs</div>
    <div class="grid cards-sm">
        ${(S.catalog.mlos || []).map((m, idx) => `<button class="tile" data-mlo="${idx}" style="gap:6px">
            <div class="name">${icon('building')} ${esc(m.label)}</div>
            <div class="sub">${esc(m.resource)}</div>
            <div class="sub" style="color:var(--dim)">
                ${m.coords.x.toFixed(0)}, ${m.coords.y.toFixed(0)}, ${m.coords.z.toFixed(0)}
                ${m.approx ? '<span class="tag warn">aprox.</span>' : ''}
            </div>
        </button>`).join('')}
    </div>`;
}

/* ---- herramientas ---- */

function viewSelf() {
    const toggles = [
        { action: 'noclip', label: 'Noclip', icon: 'move', on: S.state.noclip, hint: 'WASD + espacio/ctrl, rueda para la velocidad' },
        { action: 'godmode', label: 'God mode', icon: 'shield', on: S.state.godmode, hint: 'inmunidad total' },
        { action: 'invisible', label: 'Invisible', icon: 'ghost', on: S.state.invisible, hint: 'oculta tu ped' },
        { action: 'names', label: 'Nombres visibles', icon: 'eye', on: S.state.names, hint: 'ID y nombre sobre los jugadores cercanos' },
    ];

    const vehicleTools = [
        { action: 'repairVehicle', label: 'Reparar', icon: 'wrench' },
        { action: 'cleanVehicle', label: 'Limpiar', icon: 'refresh' },
        { action: 'tuneVehicle', label: 'Tunear al maximo', icon: 'gauge' },
        { action: 'refuelVehicle', label: 'Llenar deposito', icon: 'zap' },
        { action: 'flipVehicle', label: 'Enderezar', icon: 'move' },
        { action: 'deleteVehicle', label: 'Eliminar', icon: 'trash', cls: 'danger' },
    ];

    return `
    <div class="section-title">Modo administrador</div>
    <div class="grid cards">
        ${toggles.map((t) => `<div class="card">
            <h3>${esc(t.label)}</h3>
            <p>${esc(t.hint)}</p>
            <div style="margin-top:11px">
                <button class="btn ${t.on ? 'on' : ''}" data-quick="${t.action}">
                    ${icon(t.icon)} ${t.on ? 'Activado' : 'Desactivado'}
                </button>
            </div>
        </div>`).join('')}
    </div>

    <div class="section-title">Sobre mi</div>
    <div class="row">
        ${can('revive') ? `<button class="btn good" data-quick="selfRevive">${icon('heart')} Revivirme</button>` : ''}
        ${can('heal') ? `<button class="btn good" data-quick="selfHeal">${icon('heart')} Curarme</button>` : ''}
        ${can('armor') ? `<button class="btn" data-quick="selfArmor">${icon('shield')} Chaleco completo</button>` : ''}
        <button class="btn warn" data-quick="clearWeapons">${icon('trash')} Quitar armas del ped</button>
        <button class="btn" data-quick="copyCoords">${icon('copy')} Copiar mis coordenadas</button>
        ${S.state.spectating ? `<button class="btn danger" data-quick="stopSpectate">${icon('eye')} Dejar de espectar</button>` : ''}
    </div>

    ${can('massActions') ? `
    <div class="section-title">${icon('users')} Todos los jugadores</div>
    <div class="row">
        <button class="btn good" data-mass="reviveAll">${icon('heart')} Revivir a todos</button>
        <button class="btn good" data-mass="healAll">${icon('heart')} Curar a todos</button>
        <button class="btn warn" data-mass="bringAll">${icon('move')} Traer a todos</button>
        <button class="btn" data-mass="unfreezeAll">${icon('snow')} Descongelar a todos</button>
    </div>` : ''}

    ${can('worldCleanup') ? `
    <div class="section-title">${icon('broom')} Limpieza del mundo</div>
    <div class="row">
        <button class="btn warn" data-clean="emptyVehicles">${icon('car')} Borrar vehiculos vacios</button>
        <button class="btn warn" data-clean="strayPeds">${icon('face')} Borrar peds sueltos</button>
    </div>` : ''}

    <div class="section-title">Vehiculo actual o mas cercano</div>
    <div class="row">
        ${vehicleTools.map((t) => `<button class="btn ${t.cls || ''}" data-quick="${t.action}">${icon(t.icon)} ${esc(t.label)}</button>`).join('')}
    </div>`;
}

/* ---- apariencia ---- */

function viewPeds() {
    const groups = S.catalog.pedGroups || [];
    const q = S.search.toLowerCase();

    let peds = [];
    if (q) {
        groups.forEach((g) => g.peds.forEach((p) => peds.push({ ...p, group: g.label })));
        peds = peds.filter((p) => p.label.toLowerCase().includes(q) || p.model.toLowerCase().includes(q));
    } else {
        const group = groups.find((g) => g.id === S.pedGroup) || groups[0];
        if (group) {
            S.pedGroup = group.id;
            peds = group.peds.map((p) => ({ ...p, group: group.label }));
        }
    }

    const chips = groups.map((g) => `<button class="chip ${!q && S.pedGroup === g.id ? 'active' : ''}" data-pedgroup="${esc(g.id)}">
        ${esc(g.label)} <span style="opacity:.55">${g.count}</span></button>`).join('');

    const target = S.target ? S.players.find((p) => p.id === S.target) : null;
    const destino = target ? `${target.id} · ${esc(target.firstname || target.name)}` : 'ti mismo';

    return `
    <div class="section-title">${icon('shirt')} Menu de illenium</div>
    <div class="row">
        ${can('pedMenu') ? `
            <button class="btn primary" data-pedmenu="self">${icon('shirt')} Abrir mi menu de apariencia</button>
            ${target ? `<button class="btn" data-pedmenu="${target.id}">${icon('shirt')} Abrir el menu de ${esc(target.firstname || target.name)}</button>` : ''}
            <span class="tag">equivale a /pedmenu</span>
        ` : '<span class="empty">Sin permiso para abrir el menu de apariencia.</span>'}
    </div>

    <div class="section-title">Cambiar modelo de ped</div>
    ${targetSelector()}
    <div class="row" style="margin-top:12px">
        <button class="btn" data-pedcustom="1">${icon('face')} Escribir un modelo a mano...</button>
        <span class="tag warn">se aplicara a ${destino}</span>
    </div>

    <div class="chips" style="margin-top:14px">${chips}</div>
    <div class="section-title">${q ? `${peds.length} resultados` : 'Modelos'}</div>
    ${pedsGrid(peds)}`;
}

function pedsGrid(peds) {
    if (!peds.length) return '<div class="empty">Nada que coincida.</div>';

    // Son cientos de modelos con foto: se pintan por lotes como los vehiculos
    S.pending = peds;
    S.rendered = Math.min(S.pageSize, peds.length);

    return `<div class="grid cards-sm" id="list">${peds.slice(0, S.rendered).map(pedTile).join('')}</div>
        ${moreButton(peds.length)}`;
}

function pedTile(p) {
    return `<div class="ped-tile">
        ${thumb(p.image, 'face')}
        <div class="name">${esc(p.label)} ${p.custom ? '<span class="tag ok">propio</span>' : ''}</div>
        <div class="sub">${esc(p.model)}</div>
        <div class="row">
            <button class="btn small" data-ped="${esc(p.model)}">${icon('check')} Aplicar</button>
            <button class="btn small ghost" data-copy="${esc(p.model)}">${icon('copy')}</button>
        </div>
    </div>`;
}

/* ---- economia ---- */

function viewEconomy() {
    const e = S.economy;
    if (!e) return '<div class="empty">Cargando...</div>';

    const q = S.search.toLowerCase();
    const players = (e.players || []).filter((p) => !q
        || p.name.toLowerCase().includes(q)
        || p.character.toLowerCase().includes(q)
        || String(p.id) === q
        || (p.citizenid || '').toLowerCase().includes(q));

    const soc = S.societies;
    let societies = '';

    if (can('societies')) {
        if (!soc || !soc.available) {
            societies = `
            <div class="section-title">${icon('bank')} Cuentas de sociedad</div>
            <div class="empty">Renewed-Banking no esta iniciado.</div>`;
        } else {
            societies = `
            <div class="section-title">${icon('bank')} Cuentas de sociedad</div>
            ${soc.accounts.length ? `<div class="res-list">${soc.accounts.map((a) => `
                <div class="res">
                    <div class="dot started"></div>
                    <div class="res-main">
                        <div class="name">${esc(a.label || a.name)}</div>
                        <div class="meta"><span>${esc(a.name)}</span><span>${money(a.money)}</span></div>
                    </div>
                    <div class="res-actions">
                        ${can('editSocieties') ? `
                            <button class="btn small good" data-soc="add" data-account="${esc(a.name)}">${icon('money')} Anadir</button>
                            <button class="btn small danger" data-soc="remove" data-account="${esc(a.name)}">${icon('money')} Quitar</button>` : ''}
                    </div>
                </div>`).join('')}</div>`
                : '<div class="empty">Ninguna cuenta de sociedad con saldo consultable.</div>'}`;
        }
    }

    return `
    <div class="grid stats">
        ${stat('money', 'Efectivo total', money(e.totalCash), 'de los conectados')}
        ${stat('bank', 'Banco total', money(e.totalBank), 'de los conectados')}
        ${stat('money', 'Total en circulacion', money(e.total), 'efectivo + banco')}
        ${stat('users', 'Media por jugador', money(e.average), `${(e.players || []).length} conectados`)}
    </div>

    <div class="section-title">Jugadores ${q ? `· ${players.length} resultados` : '· por patrimonio'}</div>
    ${players.length ? `<div class="res-list">${players.map(economyRow).join('')}</div>`
        : '<div class="empty">Nada que coincida.</div>'}

    ${societies}`;
}

function economyRow(p) {
    return `<div class="res">
        <div class="dot started"></div>
        <div class="res-main">
            <div class="name">${esc(p.character.trim() || p.name)} <span class="tag">${p.id}</span></div>
            <div class="meta">
                <span>${esc(p.job)}</span>
                <span>efectivo ${money(p.cash)}</span>
                <span>banco ${money(p.bank)}</span>
                <span style="color:var(--accent-2)">total ${money(p.total)}</span>
            </div>
        </div>
        <div class="res-actions">
            ${can('editEconomy') ? `
                <button class="btn small good" data-eco="add" data-target="${p.id}">${icon('money')} Dar</button>
                <button class="btn small danger" data-eco="remove" data-target="${p.id}">Quitar</button>
                <button class="btn small" data-eco="set" data-target="${p.id}">Fijar</button>` : ''}
        </div>
    </div>`;
}

/* ---- permisos ---- */

function viewPermissions() {
    const d = S.perms2;
    if (!d) return '<div class="empty">Cargando...</div>';

    const groups = d.groups || [];
    const editable = can('editPermissions');

    return `
    <div class="section-title">${icon('key')} Grupos disponibles</div>
    <div class="grid cards">
        ${groups.map((g) => `<div class="card">
            <h3>${esc(g.label)} <span class="tag">${esc(g.name)}</span></h3>
            <p>${esc(g.description)}</p>
        </div>`).join('')}
    </div>

    ${editable ? '' : `<div class="empty" style="padding:14px 0">
        Solo lectura: conceder o quitar grupos exige el ACE
        <code>${esc(S.aces.editPermissions || 'god')}</code>.</div>`}

    <div class="section-title">Jugadores conectados</div>
    <div class="res-list">
        ${(d.players || []).map((p) => `<div class="res">
            <div class="dot ${p.groups.length ? 'started' : 'stopped'}"></div>
            <div class="res-main">
                <div class="name">${esc(p.name)} <span class="tag">${p.id}</span>
                    ${p.isWildcard ? '<span class="tag warn">comodin *</span>' : ''}</div>
                <div class="meta">
                    ${p.groups.length
                        ? p.groups.map((g) => `<span class="tag ok">${esc(g)}</span>`).join('')
                        : '<span>sin grupos</span>'}
                    <span>${esc(p.citizenid || '')}</span>
                </div>
            </div>
            <div class="res-actions">
                ${editable ? groups.map((g) => p.groups.includes(g.name)
                    ? `<button class="btn small danger" data-perm="revoke" data-target="${p.id}" data-group="${esc(g.name)}">-${esc(g.name)}</button>`
                    : `<button class="btn small good" data-perm="grant" data-target="${p.id}" data-group="${esc(g.name)}">+${esc(g.name)}</button>`).join('') : ''}
            </div>
        </div>`).join('')}
    </div>

    <div class="section-title">Guardados por la tablet</div>
    <p style="font-size:11.5px;color:var(--muted);margin-bottom:12px">
        Los ACE de FiveM no sobreviven a un reinicio, asi que la tablet guarda lo que
        concede en <code>data/admins.json</code> y lo reaplica al arrancar. Lo que pusiste
        a mano en el <code>server.cfg</code> no aparece aqui y no se toca.
    </p>
    ${(d.stored || []).length ? `<div class="res-list">${d.stored.map((a) => `
        <div class="res">
            <div class="dot started"></div>
            <div class="res-main">
                <div class="name">${esc(a.name || a.identifier)} <span class="tag ok">${esc(a.group)}</span></div>
                <div class="meta">
                    <span>${esc(a.identifier)}</span>
                    ${a.grantedBy ? `<span>por ${esc(a.grantedBy)}</span>` : ''}
                    ${a.grantedAt ? `<span>${esc(a.grantedAt)}</span>` : ''}
                </div>
            </div>
            <div class="res-actions">
                ${editable ? `<button class="btn small danger" data-perm="forget" data-identifier="${esc(a.identifier)}">${icon('trash')} Olvidar</button>` : ''}
            </div>
        </div>`).join('')}</div>`
        : '<div class="empty">La tablet no ha concedido ningun permiso todavia.</div>'}`;
}

/* ---- historial ---- */

function viewLogs() {
    const q = S.search.toLowerCase();
    const logs = S.logs.filter((l) => !q
        || l.message.toLowerCase().includes(q)
        || l.admin.toLowerCase().includes(q)
        || l.category.toLowerCase().includes(q));

    if (!logs.length) {
        return `<div class="empty">${S.logs.length
            ? 'Nada que coincida con el filtro.'
            : 'Sin acciones registradas en esta sesion. El historial se vacia al reiniciar el recurso.'}</div>`;
    }

    return `<div class="section-title">${logs.length} acciones · las mas recientes primero</div>
    <div class="res-list">
        ${logs.map((l) => `<div class="res">
            <div class="dot started"></div>
            <div class="res-main">
                <div class="name" style="font-family:inherit;font-weight:500">${esc(l.message)}</div>
                <div class="meta">
                    <span>${esc(l.time)}</span>
                    <span class="tag">${esc(l.category)}</span>
                    <span>${esc(l.admin)}</span>
                </div>
            </div>
        </div>`).join('')}
    </div>`;
}

/* ---- robos ---- */

function viewHeists() {
    const list = S.robberies;
    const bmx = S.bmx && S.bmx.ok ? S.bmx : null;
    const manage = can('manageResources');

    const resources = list.length
        ? `<div class="res-list">${list.map((r) => resourceRow({ ...r, protected: !manage })).join('')}</div>`
        : '<div class="empty">No se ha encontrado ningun recurso en la carpeta [robos].</div>';

    let bmxBlock = '';

    if (!list.some((r) => r.name === 'dwk_bmx_robbery')) {
        bmxBlock = '';
    } else if (!bmx) {
        bmxBlock = `
        <div class="section-title">${icon('bike')} BMX Robbery</div>
        <div class="empty">El recurso esta parado: inicialo arriba para ver sus estadisticas y ajustes.</div>`;
    } else {
        const st = bmx.stats || {};
        const jobs = bmx.jobs || [];

        bmxBlock = `
        <div class="section-title">${icon('bike')} BMX Robbery</div>
        <div class="grid stats">
            ${stat('mask', 'Encargos activos', st.active ?? 0, `${jobs.length} localizados`)}
            ${stat('clock', 'Cooldowns', st.cooldowns ?? 0, st.globalCooldown ? 'cooldown global activo' : 'sin cooldown global')}
            ${stat('shield', 'Policias', st.cops ?? 0, 'en servicio')}
            ${stat('pin', 'Zonas / modelos', `${st.zones ?? 0} / ${st.models ?? 0}`, 'configurados')}
        </div>

        <div class="row" style="margin-top:14px">
            <button class="btn primary" data-bmx="panel">${icon('wrench')} Abrir su panel completo</button>
            <button class="btn" data-bmx="forceStart">${icon('play')} Forzar encargo</button>
            <button class="btn warn" data-bmx="resetAllCooldowns">${icon('refresh')} Resetear cooldowns</button>
            <button class="btn danger" data-bmx="cancelAllJobs">${icon('ban')} Cancelar todos</button>
        </div>

        <div class="section-title">Encargos en curso</div>
        ${jobs.length ? `<div class="res-list">${jobs.map(bmxJobRow).join('')}</div>`
            : '<div class="empty">Ningun encargo activo ahora mismo.</div>'}`;
    }

    return `
    <div class="section-title">${icon('server')} Recursos de robos</div>
    ${manage ? '' : '<div class="empty" style="padding:10px 0">Solo lectura: te falta el permiso manageResources.</div>'}
    ${resources}
    ${bmxBlock}`;
}

function bmxJobRow(j) {
    return `<div class="res">
        <div class="dot ${j.online ? 'started' : 'stopped'}" title="${j.online ? 'conectado' : 'desconectado'}"></div>
        <div class="res-main">
            <div class="name">${esc(j.name || j.citizenid)}</div>
            <div class="meta">
                <span>${esc(j.zone || '?')}</span>
                ${j.model ? `<span>${esc(j.model)}</span>` : ''}
                ${j.src ? `<span>ID ${j.src}</span>` : '<span>offline</span>'}
                <span>${esc(j.citizenid)}</span>
            </div>
        </div>
        <div class="res-actions">
            <button class="btn small" data-bmxjob="jobCoords" data-cid="${esc(j.citizenid)}">${icon('move')} Ir</button>
            <button class="btn small danger" data-bmxjob="cancelJob" data-cid="${esc(j.citizenid)}">${icon('ban')} Cancelar</button>
        </div>
    </div>`;
}

/* ---- recursos ---- */

function viewResources() {
    const q = S.search.toLowerCase();
    const all = S.resources;

    let list = all;
    if (S.resFilter === 'started') list = list.filter((r) => r.state === 'started');
    else if (S.resFilter === 'stopped') list = list.filter((r) => r.state !== 'started');

    list = list.filter((r) => !q || r.name.toLowerCase().includes(q));

    const started = all.filter((r) => r.state === 'started').length;

    return `
    <div class="row">
        ${can('manageResources') ? `<button class="btn primary" id="btn-res-refresh">${icon('refresh')} Refresh</button>` : ''}
        <div class="chips">
            <button class="chip ${S.resFilter === 'all' ? 'active' : ''}" data-resfilter="all">Todos (${all.length})</button>
            <button class="chip ${S.resFilter === 'started' ? 'active' : ''}" data-resfilter="started">Iniciados (${started})</button>
            <button class="chip ${S.resFilter === 'stopped' ? 'active' : ''}" data-resfilter="stopped">Parados (${all.length - started})</button>
        </div>
    </div>

    <div class="section-title">${list.length} recursos</div>
    ${list.length ? `<div class="res-list">${list.map(resourceRow).join('')}</div>`
        : '<div class="empty">Nada que coincida con la busqueda.</div>'}`;
}

function resourceRow(r) {
    const on = r.state === 'started';
    const manage = can('manageResources');

    return `<div class="res">
        <div class="dot ${esc(r.state)}" title="${esc(r.state)}"></div>
        <div class="res-main">
            <div class="name">${esc(r.name)} ${r.protected ? '<span class="tag warn">protegido</span>' : ''}</div>
            <div class="meta">
                <span>${esc(r.state)}</span>
                ${r.version ? `<span>v${esc(r.version)}</span>` : ''}
                ${r.author ? `<span>${esc(r.author)}</span>` : ''}
            </div>
        </div>
        <div class="res-actions">
            ${manage ? (on
                ? `<button class="btn small" data-res="restart" data-resname="${esc(r.name)}" ${r.protected ? 'disabled' : ''}>${icon('refresh')} Restart</button>
                   <button class="btn small danger" data-res="stop" data-resname="${esc(r.name)}" ${r.protected ? 'disabled' : ''}>${icon('square')} Stop</button>`
                : `<button class="btn small good" data-res="start" data-resname="${esc(r.name)}">${icon('play')} Ensure</button>`) : ''}
        </div>
    </div>`;
}

/* --------------------------------------------------------------- drawer */

function openDrawer(id) {
    const p = S.players.find((x) => x.id === id);
    if (!p) return;

    S.selected = id;
    el('drawer-title').textContent = `${p.firstname || p.name} ${p.lastname || ''}`.trim();
    el('drawer-sub').textContent = `ID ${p.id} · ${p.name} · ${p.citizenid || 'sin ciudadano'}`;

    const act = (action, label, ico, cls = '') => can(action)
        ? `<button class="btn ${cls}" data-act="${action}">${icon(ico)} ${esc(label)}</button>` : '';

    el('drawer-body').innerHTML = `
        <div class="kv"><span>Trabajo</span><span>${esc(p.job)} ${esc(p.grade)}</span></div>
        ${p.gang ? `<div class="kv"><span>Banda</span><span>${esc(p.gang)}</span></div>` : ''}
        <div class="kv"><span>Efectivo</span><span>${money(p.cash)}</span></div>
        <div class="kv"><span>Banco</span><span>${money(p.bank)}</span></div>
        <div class="kv"><span>Vida / chaleco</span><span>${p.health} / ${Math.round(p.armour)}</span></div>
        <div class="kv"><span>Ping</span><span>${p.ping} ms</span></div>
        <div class="kv"><span>Bucket</span><span>${p.bucket}</span></div>
        <div class="kv"><span>Posicion</span><span>${p.coords.x}, ${p.coords.y}, ${p.coords.z}</span></div>

        <div class="section-title">Movimiento</div>
        <div class="grid-btns">
            ${act('goto', 'Ir a el', 'move')}
            ${act('bring', 'Traerlo', 'move')}
            ${act('spectate', 'Espectar', 'eye')}
            ${act('freeze', 'Congelar', 'snow', 'warn')}
        </div>

        <div class="section-title">Salud</div>
        <div class="grid-btns">
            ${act('revive', 'Revivir', 'heart', 'good')}
            ${act('heal', 'Curar', 'heart', 'good')}
            ${act('armor', 'Chaleco', 'shield')}
            ${act('kill', 'Matar', 'alert', 'danger')}
        </div>

        <div class="section-title">Apariencia</div>
        <div class="grid-btns">
            ${can('pedMenu') ? `<button class="btn" data-pedmenu="${p.id}">${icon('shirt')} Abrir pedmenu</button>` : ''}
            ${can('setPed') ? `<button class="btn" data-act="setPed">${icon('face')} Cambiar ped</button>` : ''}
        </div>

        <div class="section-title">Inventario y datos</div>
        <div class="grid-btns">
            ${act('openInventory', 'Ver inventario', 'box')}
            ${act('setMoney', 'Dar dinero', 'money')}
            ${act('setJob', 'Cambiar trabajo', 'user-cog')}
            ${act('setGang', 'Cambiar banda', 'user-cog')}
            ${act('bucket', 'Mover de bucket', 'globe')}
            ${act('identifiers', 'Identificadores', 'copy')}
            ${act('clearInventory', 'Vaciar inventario', 'trash', 'danger')}
        </div>

        <div class="section-title">Sanciones</div>
        <div class="grid-btns">
            ${act('kick', 'Expulsar', 'boot', 'warn')}
            ${act('ban', 'Banear', 'ban', 'danger')}
        </div>

        <div class="section-title">Copiar</div>
        <div class="grid-btns">
            <button class="btn ghost" data-copy="${esc(p.citizenid || '')}">${icon('copy')} Ciudadano</button>
            <button class="btn ghost" data-copy="${p.coords.x}, ${p.coords.y}, ${p.coords.z}">${icon('copy')} Coordenadas</button>
        </div>`;

    el('drawer').classList.remove('hidden');
    bindDrawer(p);
}

function closeDrawer() {
    el('drawer').classList.add('hidden');
    S.selected = null;
}

el('drawer-close').addEventListener('click', closeDrawer);

/* --------------------------------------------------------------- acciones */

async function playerAction(action, target, data) {
    const res = await post('playerAction', { action, target, data });
    if (res.ok && S.selected) setTimeout(() => { if (S.selected) openDrawer(S.selected); }, 250);
    return res;
}

function bindDrawer(p) {
    const body = el('drawer-body');

    body.querySelectorAll('[data-act]').forEach((btn) => {
        btn.addEventListener('click', async () => {
            const action = btn.dataset.act;

            if (action === 'freeze') {
                await playerAction('freeze', p.id, { state: !btn.classList.contains('on') });
                btn.classList.toggle('on');
                return;
            }

            if (action === 'armor') {
                const values = await askModal({
                    title: 'Chaleco', desc: `Nivel de chaleco para ${p.firstname || p.name}.`,
                    fields: [{ name: 'amount', label: 'Cantidad (0-100)', type: 'number', value: 100, min: 0, max: 100 }],
                });
                if (values) await playerAction('armor', p.id, { amount: Number(values.amount) });
                return;
            }

            if (action === 'setMoney') {
                const values = await askModal({
                    title: 'Dinero', desc: 'Positivo suma, negativo resta. El modo "fijar" establece el saldo exacto.',
                    fields: [
                        { name: 'account', label: 'Cuenta', type: 'select', options: [{ value: 'cash', label: 'Efectivo' }, { value: 'bank', label: 'Banco' }] },
                        { name: 'mode', label: 'Modo', type: 'select', options: [{ value: 'add', label: 'Sumar / restar' }, { value: 'set', label: 'Fijar saldo' }] },
                        { name: 'amount', label: 'Cantidad', type: 'number', value: 1000 },
                    ],
                });
                if (values) await playerAction('setMoney', p.id, { account: values.account, mode: values.mode, amount: Number(values.amount) });
                return;
            }

            if (action === 'setJob' || action === 'setGang') {
                const isJob = action === 'setJob';
                const groups = isJob ? S.groups.jobs : S.groups.gangs;
                if (!groups.length) return;

                const values = await askModal({
                    title: isJob ? 'Cambiar trabajo' : 'Cambiar banda',
                    fields: [
                        { name: 'group', label: isJob ? 'Trabajo' : 'Banda', type: 'select', options: groups.map((g) => ({ value: g.name, label: `${g.label} (${g.name})` })) },
                        { name: 'grade', label: 'Grado', type: 'number', value: 0, min: 0 },
                    ],
                });
                if (!values) return;

                await playerAction(action, p.id, isJob
                    ? { job: values.group, grade: Number(values.grade) }
                    : { gang: values.group, grade: Number(values.grade) });
                return;
            }

            if (action === 'bucket') {
                const values = await askModal({
                    title: 'Routing bucket', desc: 'El bucket 0 es el mundo principal.',
                    fields: [{ name: 'bucket', label: 'Bucket', type: 'number', value: p.bucket, min: 0 }],
                });
                if (values) await playerAction('bucket', p.id, { bucket: Number(values.bucket) });
                return;
            }

            if (action === 'kick') {
                const values = await askModal({
                    title: 'Expulsar jugador', desc: `${p.name} sera desconectado.`, danger: true, confirm: 'Expulsar',
                    fields: [{ name: 'reason', label: 'Motivo', type: 'textarea', placeholder: 'Motivo visible para el jugador' }],
                });
                if (values) { await playerAction('kick', p.id, { reason: values.reason }); closeDrawer(); }
                return;
            }

            if (action === 'ban') {
                const values = await askModal({
                    title: 'Banear jugador', desc: 'Deja las horas en 0 para un baneo permanente.', danger: true, confirm: 'Banear',
                    fields: [
                        { name: 'reason', label: 'Motivo', type: 'textarea', placeholder: 'Motivo del baneo' },
                        { name: 'hours', label: 'Duracion en horas (0 = permanente)', type: 'number', value: 24, min: 0 },
                    ],
                });
                if (values) { await playerAction('ban', p.id, { reason: values.reason, hours: Number(values.hours) }); closeDrawer(); }
                return;
            }

            if (action === 'clearInventory') {
                const values = await askModal({
                    title: 'Vaciar inventario', desc: `Se borrara TODO el inventario de ${p.name}. No se puede deshacer.`,
                    danger: true, confirm: 'Vaciar', fields: [],
                });
                if (values) await playerAction('clearInventory', p.id);
                return;
            }

            if (action === 'identifiers') {
                const res = await post('getIdentifiers', { target: p.id });
                if (!res.ok || !res.identifiers) return;

                await askModal({
                    title: 'Identificadores', desc: 'Selecciona el texto para copiarlo.',
                    confirm: 'Cerrar',
                    fields: res.identifiers.map((i) => ({ name: i.type, label: i.type, value: i.value })),
                });
                return;
            }

            if (action === 'spectate') {
                await post('spectate', { target: p.id });
                return;
            }

            if (action === 'setPed') {
                const values = await askModal({
                    title: 'Cambiar ped',
                    desc: `Modelo de ped que se aplicara a ${p.firstname || p.name}.`,
                    fields: [{ name: 'model', label: 'Modelo', value: 'mp_m_freemode_01', placeholder: 'mp_m_freemode_01, a_c_chop, s_m_y_cop_01...' }],
                });
                if (values && values.model.trim()) {
                    await post('setPed', { model: values.model.trim(), target: p.id });
                }
                return;
            }

            await playerAction(action, p.id);
        });
    });
}

/* La vista se redibuja por completo en cada render y las listas largas crecen
   por lotes, asi que se usa delegacion: un unico listener en el contenedor. */

async function askCount(title, value) {
    const values = await askModal({
        title,
        fields: [{ name: 'count', label: 'Unidades', type: 'number', value, min: 1 }],
    });
    return values ? Number(values.count) : null;
}

async function onViewClick(event) {
    const hit = (sel) => event.target.closest(sel);

    // Botones de cantidad dentro de las tarjetas: van primero
    const ammoBtn = hit('[data-ammo]');
    if (ammoBtn) {
        event.stopPropagation();
        let count = ammoBtn.dataset.count;
        if (count === 'ask') {
            count = await askCount('Cantidad de municion', 100);
            if (count === null) return;
        }
        return void post('giveAmmo', { item: ammoBtn.dataset.ammo, count: Number(count), target: S.target });
    }

    const itemBtn = hit('[data-item]');
    if (itemBtn) {
        event.stopPropagation();
        let count = itemBtn.dataset.count;
        if (count === 'ask') {
            count = await askCount('Cantidad', 1);
            if (count === null) return;
        }
        return void post('giveItem', { item: itemBtn.dataset.item, count: Number(count), target: S.target });
    }

    const copyBtn = hit('[data-copy]');
    if (copyBtn) return void post('copy', { text: copyBtn.dataset.copy });

    const pedMenuBtn = hit('[data-pedmenu]');
    if (pedMenuBtn) {
        const raw = pedMenuBtn.dataset.pedmenu;
        return void post('openPedMenu', { target: raw === 'self' ? null : Number(raw) });
    }

    const pedBtn = hit('[data-ped]');
    if (pedBtn) return void post('setPed', { model: pedBtn.dataset.ped, target: S.target });

    if (hit('[data-pedcustom]')) {
        const values = await askModal({
            title: 'Modelo de ped a mano',
            desc: 'Cualquier modelo cargado en el servidor. Se valida en el cliente antes de aplicarlo.',
            fields: [{ name: 'model', label: 'Modelo', value: '', placeholder: 'mp_m_freemode_01, a_c_chop, s_m_y_cop_01...' }],
        });
        if (values && values.model.trim()) post('setPed', { model: values.model.trim(), target: S.target });
        return;
    }

    const pedGroup = hit('[data-pedgroup]');
    if (pedGroup) { S.pedGroup = pedGroup.dataset.pedgroup; S.pageSize = BATCH; return render(true); }

    const mlo = hit('[data-mlo]');
    if (mlo) {
        const m = (S.catalog.mlos || [])[Number(mlo.dataset.mlo)];
        if (m) post('teleport', { coords: m.coords, label: m.label });
        return;
    }

    const eco = hit('[data-eco]');
    if (eco) {
        const mode = eco.dataset.eco;
        const target = Number(eco.dataset.target);
        const titles = { add: 'Dar dinero', remove: 'Quitar dinero', set: 'Fijar saldo' };

        const values = await askModal({
            title: titles[mode],
            fields: [
                { name: 'account', label: 'Cuenta', type: 'select', options: [
                    { value: 'cash', label: 'Efectivo' }, { value: 'bank', label: 'Banco' }] },
                { name: 'amount', label: 'Cantidad', type: 'number', value: 1000, min: 0 },
            ],
        });
        if (!values) return;

        await post('economyAction', { target, data: { mode, account: values.account, amount: Number(values.amount) } });
        return loadEconomy();
    }

    const soc = hit('[data-soc]');
    if (soc) {
        const mode = soc.dataset.soc;
        const account = soc.dataset.account;

        const values = await askModal({
            title: `${mode === 'add' ? 'Anadir a' : 'Quitar de'} ${account}`,
            fields: [{ name: 'amount', label: 'Cantidad', type: 'number', value: 1000, min: 1 }],
        });
        if (!values) return;

        await post('societyAction', { account, data: { mode, amount: Number(values.amount) } });
        return loadEconomy();
    }

    const perm = hit('[data-perm]');
    if (perm) {
        const action = perm.dataset.perm;

        if (action === 'forget') {
            const confirmed = await askModal({
                title: 'Olvidar permiso guardado',
                desc: 'Se quitara de data/admins.json y se revocara el grupo. Si tambien esta en el server.cfg, seguira teniendolo al reconectar.',
                danger: true, confirm: 'Olvidar', fields: [],
            });
            if (!confirmed) return;

            await post('permissionAction', { action, data: { identifier: perm.dataset.identifier } });
            return loadPermissions();
        }

        const group = perm.dataset.group;

        if (action === 'grant' && group === 'god') {
            const confirmed = await askModal({
                title: 'Conceder god',
                desc: 'god incluye la gestion de permisos: podra dar y quitar admin a cualquiera, incluido a ti.',
                danger: true, confirm: 'Conceder god', fields: [],
            });
            if (!confirmed) return;
        }

        await post('permissionAction', { action, data: { target: Number(perm.dataset.target), group } });
        return loadPermissions();
    }

    const mass = hit('[data-mass]');
    if (mass) {
        const action = mass.dataset.mass;
        const labels = {
            reviveAll: 'Revivir a todos los jugadores conectados',
            healAll: 'Curar a todos los jugadores conectados',
            bringAll: 'Traer a todos los jugadores a tu posicion',
            unfreezeAll: 'Descongelar a todos los jugadores',
        };

        const confirmed = await askModal({
            title: labels[action], desc: 'Afecta a todos los conectados a la vez.',
            danger: action === 'bringAll', confirm: 'Adelante', fields: [],
        });
        if (!confirmed) return;

        return void post('massAction', { action });
    }

    const clean = hit('[data-clean]');
    if (clean) {
        const action = clean.dataset.clean;
        const labels = {
            emptyVehicles: 'Borrar todos los vehiculos sin nadie dentro',
            strayPeds: 'Borrar todos los peds que no sean jugadores',
        };

        const confirmed = await askModal({
            title: labels[action],
            desc: 'Puede borrar vehiculos aparcados de jugadores. No se puede deshacer.',
            danger: true, confirm: 'Limpiar', fields: [],
        });
        if (!confirmed) return;

        return void post('worldCleanup', { action });
    }

    const bmxBtn = hit('[data-bmx]');
    if (bmxBtn) {
        const action = bmxBtn.dataset.bmx;

        if (action === 'panel') return void post('bmxPanel');

        if (action === 'forceStart') {
            const values = await askModal({
                title: 'Forzar encargo',
                desc: 'Deja el campo vacio para forzarlo sobre ti mismo.',
                fields: [{ name: 'target', label: 'ID del jugador', type: 'number', value: '' }],
            });
            if (!values) return;

            const target = values.target === '' ? null : Number(values.target);
            await post('bmxTool', { action: 'forceStart', data: { target } });
            return loadRobberies();
        }

        if (action === 'cancelAllJobs') {
            const confirmed = await askModal({
                title: 'Cancelar todos los encargos',
                desc: 'Se cancelaran los encargos de BMX de todos los jugadores.',
                danger: true, confirm: 'Cancelar todos', fields: [],
            });
            if (!confirmed) return;
        }

        await post('bmxTool', { action });
        return loadRobberies();
    }

    const bmxJob = hit('[data-bmxjob]');
    if (bmxJob) {
        const action = bmxJob.dataset.bmxjob;
        await post('bmxTool', { action, data: { citizenid: bmxJob.dataset.cid } });
        if (action === 'cancelJob') return loadRobberies();
        return;
    }

    const resFilter = hit('[data-resfilter]');
    if (resFilter) { S.resFilter = resFilter.dataset.resfilter; return render(true); }

    if (hit('#btn-res-refresh')) {
        await post('resourceAction', { action: 'refresh' });
        return loadResources();
    }

    const resBtn = hit('[data-res]');
    if (resBtn) {
        const action = resBtn.dataset.res;
        const name = resBtn.dataset.resname;

        if (action === 'stop') {
            const confirmed = await askModal({
                title: `Parar ${name}`,
                desc: 'El recurso dejara de funcionar para todos los jugadores hasta que lo vuelvas a iniciar.',
                danger: true, confirm: 'Parar', fields: [],
            });
            if (!confirmed) return;
        }

        resBtn.disabled = true;
        await post('resourceAction', { action, name });

        // en la app de Robos hay que recargar su propia lista, no la general
        return S.view === 'heists' ? loadRobberies() : loadResources();
    }

    const player = hit('[data-player]');
    if (player) return openDrawer(Number(player.dataset.player));

    const cat = hit('[data-cat]');
    if (cat) { S.category = cat.dataset.cat; S.pageSize = BATCH; return render(true); }

    const filter = hit('[data-filter]');
    if (filter) { S.filter = filter.dataset.filter; S.pageSize = BATCH; return render(true); }

    const target = hit('[data-target]');
    if (target) {
        S.target = target.dataset.target === 'self' ? null : Number(target.dataset.target);
        return render();
    }

    const vehicle = hit('[data-vehicle]');
    if (vehicle) return void post('spawnVehicle', { model: vehicle.dataset.vehicle });

    const weapon = hit('[data-weapon]');
    if (weapon) return void post('giveWeapon', { item: weapon.dataset.weapon, target: S.target });

    const weather = hit('[data-weather]');
    if (weather) return void post('serverAction', { action: 'weather', weather: weather.dataset.weather });

    if (hit('[data-blackout]')) return void post('serverAction', { action: 'blackout' });

    const time = hit('[data-time]');
    if (time) {
        if (time.dataset.time === 'ask') {
            const values = await askModal({
                title: 'Hora exacta',
                fields: [
                    { name: 'hour', label: 'Hora (0-23)', type: 'number', value: 12, min: 0, max: 23 },
                    { name: 'minute', label: 'Minuto (0-59)', type: 'number', value: 0, min: 0, max: 59 },
                ],
            });
            if (!values) return;
            return void post('serverAction', { action: 'time', hour: Number(values.hour), minute: Number(values.minute) });
        }
        return void post('serverAction', { action: 'time', hour: Number(time.dataset.time), minute: 0 });
    }

    if (hit('#btn-announce')) {
        const values = await askModal({
            title: 'Anuncio global', desc: 'Se enviara al chat de todos los jugadores.',
            fields: [{ name: 'message', label: 'Mensaje', type: 'textarea' }],
        });
        if (values && values.message.trim()) post('serverAction', { action: 'announce', message: values.message });
        return;
    }

    const tp = hit('[data-tp]');
    if (tp) {
        const key = tp.dataset.tp;

        if (key === 'waypoint') return void post('selfAction', { action: 'waypoint' });

        if (key === 'coords') {
            const values = await askModal({
                title: 'Teletransporte', desc: 'Puedes pegar "x, y, z" entero en el campo X.',
                fields: [
                    { name: 'x', label: 'X', value: '' },
                    { name: 'y', label: 'Y', value: '' },
                    { name: 'z', label: 'Z', value: '' },
                ],
            });
            if (!values) return;

            let [x, y, z] = [values.x, values.y, values.z];
            const parts = String(x).match(/-?\d+(\.\d+)?/g);
            if (parts && parts.length >= 3) [x, y, z] = parts;

            if ([x, y, z].some((n) => n === '' || isNaN(Number(n)))) return;
            return void post('teleport', { coords: { x: Number(x), y: Number(y), z: Number(z) }, label: 'las coordenadas' });
        }

        const preset = S.catalog.teleports[Number(key)];
        if (preset) post('teleport', { coords: preset.coords, label: preset.label });
        return;
    }

    const quick = hit('[data-quick]');
    if (quick) {
        const action = quick.dataset.quick;

        if (action === 'selfRevive') return void await playerAction('revive', S.self.source);
        if (action === 'selfHeal') return void await playerAction('heal', S.self.source);
        if (action === 'selfArmor') return void await playerAction('armor', S.self.source, { amount: 100 });

        const res = await post('selfAction', { action });
        if (res.toggle) S.state[res.toggle] = res.state;
        return render();
    }

    if (hit('#btn-more')) {
        // Antes se insertaban las tarjetas nuevas en el DOM, pero el refresco
        // periodico redibujaba la vista y las tiraba. Creciendo el lote y
        // redibujando, el estado es el mismo tras cada refresco. render()
        // conserva la posicion del scroll, asi que no se nota el salto.
        S.pageSize += BATCH;
        return render();
    }
}

el('view').addEventListener('click', onViewClick);

// El drawer del jugador vive fuera de #view, asi que necesita el mismo
// delegador para sus botones compartidos (copiar, abrir pedmenu...).
// Sus botones [data-act] los sigue gestionando bindDrawer aparte.
el('drawer-body').addEventListener('click', onViewClick);


/* --------------------------------------------------------------- eventos */

let searchTimer;
el('search').addEventListener('input', (e) => {
    clearTimeout(searchTimer);
    const value = e.target.value;
    searchTimer = setTimeout(() => { S.search = value; S.pageSize = BATCH; render(true); }, 140);
});

el('btn-close').addEventListener('click', close);
el('btn-refresh').addEventListener('click', () => post('refresh'));

function close() {
    if (!S.open) return;
    S.open = false;
    el('tablet').classList.add('hidden');
    closeDrawer();
    el('modal').classList.add('hidden');
    post('close');
}

document.addEventListener('keydown', (e) => {
    if (!S.open) return;

    if (e.key === 'Escape') {
        if (!el('modal').classList.contains('hidden')) return closeModal(null);
        if (!el('drawer').classList.contains('hidden')) return closeDrawer();
        return close();
    }

    if (e.key === 'F5') e.preventDefault();

    // Si el foco esta en un campo de texto, el teclado es para escribir
    if (['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement?.tagName)) return;

    // Scroll por teclado: alternativa a la rueda del raton
    const scroller = el('drawer').classList.contains('hidden') ? el('view') : el('drawer-body');
    const page = scroller.clientHeight * 0.85;
    const steps = {
        PageDown: page, PageUp: -page,
        ArrowDown: 90, ArrowUp: -90,
        End: scroller.scrollHeight, Home: -scroller.scrollHeight,
    };

    if (steps[e.key] !== undefined) {
        e.preventDefault();
        scroller.scrollBy({ top: steps[e.key], behavior: e.key.startsWith('Arrow') ? 'auto' : 'smooth' });
    }
});

window.addEventListener('message', (event) => {
    const data = event.data || {};

    if (data.action === 'open') {
        S.perms = data.perms || {};
        S.aces = data.aces || {};
        S.self = data.self || S.self;
        S.state = data.state || {};
        S.catalog = data.catalog || S.catalog;
        S.groups = data.groups || { jobs: [], gangs: [] };
        S.open = true;
        S.target = null;

        el('admin-name').textContent = S.self.name;
        el('tablet').classList.remove('hidden');
        setView(S.view || 'dashboard');
        return;
    }

    if (data.action === 'close') {
        S.open = false;
        el('tablet').classList.add('hidden');
        closeDrawer();
        el('modal').classList.add('hidden');
        return;
    }

    if (data.action === 'players') {
        S.players = data.players || [];
        renderApps();
        // el selector "entregar a" tambien depende de la lista de jugadores
        const dependsOnPlayers = ['players', 'dashboard', 'items', 'weapons', 'ammo'];
        if (S.open && dependsOnPlayers.includes(S.view)) render();
        if (S.selected && !S.players.some((p) => p.id === S.selected)) closeDrawer();
        return;
    }

    if (data.action === 'serverInfo') {
        S.info = data.info || {};
        if (S.open && (S.view === 'dashboard' || S.view === 'world')) render();
    }
});

setInterval(() => {
    el('clock').textContent = new Date().toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' });
}, 1000);
