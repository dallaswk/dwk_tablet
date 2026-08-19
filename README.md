# dwk_tablet

Tablet de administracion para servidores **FiveM con Qbox**. Todo lo que
muestra sale de los datos reales del servidor en tiempo real: no hay listas
duplicadas a mano.

- **Items, armas y municion** -> `exports.ox_inventory:Items()`, con las
  imagenes de `ox_inventory/web/images`.
- **Vehiculos** -> `exports.qbx_core:GetVehiclesByCategory()`.
- **Trabajos y bandas** -> `exports.qbx_core:GetJobs()` / `GetGangs()`.
- **Clima y hora** -> `GlobalState` de `Renewed-Weathersync`.
- **Revivir y curar** -> `exports.qbx_medical:Revive()` / `Heal()`.

## Requisitos

| Recurso | Obligatorio | Para que |
|---|---|---|
| `qbx_core` | Si | Framework, trabajos, bandas, dinero y ACE |
| `ox_lib` | Si | Utilidades compartidas |
| `ox_inventory` | Si | Items, armas y municion |
| `oxmysql` | Si | Baneos y consultas a la base de datos |
| `qbx_medical` | Opcional | Revivir y curar |
| `Renewed-Weathersync` | Opcional | Clima y hora |
| `Renewed-Banking` | Opcional | Cuentas de sociedad |
| `illenium-appearance` | Opcional | Menu de apariencia |

## Instalacion

### 1. Copiar el recurso

Deja la carpeta `dwk_tablet` dentro de tus `resources` y anadela al
`server.cfg` **despues** de `ox_inventory` y `qbx_core`:

```cfg
ensure dwk_tablet
```

### 2. Permisos (ACE)

Los permisos son ACEs de Qbox (`mod`, `admin`, `god`). Si ya usas
`qbx_adminmenu` no hay nada que configurar: se reutilizan los mismos grupos.

```cfg
add_ace group.mod   mod   allow
add_ace group.admin admin allow
add_ace group.admin mod   allow
add_ace group.god   god   allow
add_ace group.god   admin allow
add_ace group.god   mod   allow
```

Con `mod` ya se puede abrir la tablet y usar las apps de Jugadores e Items.
El resto de acciones (baneos, dinero, trabajos, mundo) piden `admin` o `god`
segun `Config.perms`. Una app cuyo ACE te falte no desaparece: aparece
bloqueada con un candado y la interfaz te dice que `add_ace` necesitas.

**Vehiculos, armas y municion** usan por defecto un ACE dedicado por accion
(`spawnVehicle`, `giveWeapon`, `giveAmmo`) para poder dar ese permiso suelto
sin subir a `admin`:

```cfg
add_ace group.spawnVehicle spawnVehicle allow
add_ace group.giveWeapon   giveWeapon   allow
add_ace group.giveAmmo     giveAmmo     allow

add_principal identifier.fivem:TU_ID group.admin
add_principal group.admin group.spawnVehicle
add_principal group.admin group.giveWeapon
add_principal group.admin group.giveAmmo
```

Si prefieres la escala simple, pon esas tres claves de vuelta a `'admin'`
en `config/shared.lua` y usa solo los ACE `mod` / `admin` / `god`.

> El `exec permissions.cfg` va en tu `server.cfg` principal, **antes** de
> `ensure dwk_tablet`. Tras tocar ACEs o `config/shared.lua` hace falta
> `restart dwk_tablet` (no basta con `refresh`) y reconectar el cliente.

### 3. `/optin`

`qbx_core` trae `requireOptIn = true` en `config/server.lua`, asi que un
admin debe ejecutar `/optin` una vez por sesion antes de poder administrar.
La tablet respeta esa regla y te avisa si no lo has hecho. Para desactivarlo
solo en la tablet, pon `Config.requireOptIn = false`.

### 4. Abrir la tablet

Comando `/tablet` o tecla **F10** (rebindable desde *Ajustes > Controles >
FiveM* en el cliente).

## Configuracion

Todo vive en `config/shared.lua`:

| Clave | Que hace |
|---|---|
| `Config.command` | Comando para abrir la tablet |
| `Config.defaultKey` | Tecla por defecto |
| `Config.requireOptIn` | Exigir `/optin` igual que `qbx_adminmenu` |
| `Config.playerRefresh` | Refresco de la lista de jugadores en ms |
| `Config.useAnimation` | Animacion de tablet en la mano al abrir |
| `Config.perms` | ACE necesario por accion |
| `Config.aceGroups` | Grupos que la app de Permisos puede conceder |
| `Config.logLimit` | Acciones que guarda el historial en memoria |
| `Config.robberyFolder` | Categoria de recursos donde viven los robos |
| `Config.protectedResources` | Recursos que la tablet nunca deja parar |
| `Config.vehicleCategories` | Categorias de vehiculos y su icono |
| `Config.ammoAmounts` | Cantidades rapidas de municion |
| `Config.itemAmounts` | Cantidades rapidas de items |
| `Config.teleports` | Destinos de teletransporte rapido |
| `Config.weathers` | Presets de clima |
| `Config.times` | Horas rapidas |
| `Config.peds` | Lista de peds (`data/peds.lua`) |
| `Config.mlos` | Interiores y MLO de tu servidor |

## Interiores y MLO (`Config.mlos`)

Viene **vacio a proposito**: cada servidor tiene sus propios interiores.
Rellenalo con los tuyos y apareceran en la seccion *Interiores y MLOs* de la
app **Mundo**:

```lua
Config.mlos = {
    { label = 'Nombre visible', resource = 'nombre_del_recurso',
      coords = { x = 0.0, y = 0.0, z = 0.0 } },

    -- approx = true marca la entrada como coordenada estimada
    { label = 'Otro interior', resource = 'otro_recurso',
      coords = { x = 0.0, y = 0.0, z = 0.0 }, approx = true },
}
```

- `resource` es el nombre de la carpeta del MLO. La entrada solo se muestra
  si ese recurso esta activo en el servidor.
- Para sacar las coordenadas: ponte donde quieras dentro del interior y usa
  **Herramientas > Copiar mis coordenadas** en la propia tablet.

## Peds propios (`data/peds.lua`)

`data/peds.lua` trae los 739 modelos base del wiki de RAGE.MP, agrupados por
categoria. Si tu servidor tiene peds propios (streamed), anadelos al
**principio** de la lista marcados con `custom = true`:

```lua
return {
    { model = 'mi_ped', label = 'Mi Ped', group = 'Servidor', custom = true },

    -- Freemode (2)
    { model = 'mp_f_freemode_01', label = 'Freemode 01', group = 'Freemode' },
    ...
}
```

Deja su miniatura en `web/img/peds/<modelo>.png`. Si no existe, la interfaz
usa `_placeholder.png`. Ese primer bloque hay que mantenerlo a mano: el resto
del fichero se puede regenerar.

## Imagenes

- `web/img/peds/` -> miniaturas de los modelos de ped, sacadas de
  `wiki.rage.mp/wiki/Peds`.
- `web/img/vehicles/` -> miniaturas de vehiculos. Ver
  `web/img/vehicles/README.md`.
- Las imagenes de items y armas **no** estan aqui: se leen en caliente de
  `ox_inventory/web/images`.

Si rehaces las miniaturas de peds: el wiki responde con un reto de Cloudflare
si el User-Agent no es el de `curl`, asi que la descarga hay que hacerla con
`curl` y no con un cliente HTTP con User-Agent personalizado.

## Robos

La app lee la carpeta indicada en `Config.robberyFolder` (por defecto
`[robos]`) con `GetResourcePath`, asi que cualquier robo nuevo que metas ahi
aparece solo, sin tocar codigo: puedes arrancarlo, pararlo y reiniciarlo.

Para robos que exponen su propia API de administracion, la tablet llama a sus
callbacks en lugar de duplicar su logica, asi que necesitas **tambien** el
permiso que ese recurso pida.

## Apps

| App | Que hace |
|---|---|
| **Panel** | Jugadores conectados, heridos, hora, clima, uptime y accesos rapidos |
| **Jugadores** | Ficha por jugador: movimiento, salud, inventario, datos y sanciones |
| **Items** | Catalogo de `ox_inventory` con entrega a ti o a otro jugador |
| **Armas** | Armas y municion, con el mismo selector de destinatario |
| **Vehiculos** | Catalogo por categorias con spawn |
| **Mundo** | Hora, clima, apagon, anuncio global, teletransportes e interiores |
| **Apariencia** | Menu de apariencia y cambio de modelo de ped |
| **Robos** | Recursos de la carpeta de robos con start / stop / restart |
| **Economia** | Dinero de los conectados, totales del servidor y cuentas de sociedad |
| **Permisos** | Grupos ACE de los conectados, con concesion y revocacion persistente |
| **Recursos** | Todos los recursos: estado, version, autor, busqueda y refresh / ensure / restart / stop |
| **Historial** | Todo lo hecho desde la tablet en esta sesion: quien, que y cuando |
| **Herramientas** | Noclip, god mode, invisible, nombres sobre jugadores, reparar / limpiar / tunear / repostar el vehiculo actual |

### Acciones por jugador

Movimiento (ir a, traer, espectar, congelar), salud (revivir, curar, chaleco,
matar), inventario y datos (ver inventario, dinero, trabajo, banda, bucket,
identificadores, vaciar inventario) y sanciones (expulsar, banear).

### Baneos

Se escriben en la tabla `bans` con el mismo formato que `qbx_adminmenu`, asi
que el sistema de baneos de `qbx_core` los reconoce.

## Permisos persistentes

Los ACE de FiveM viven solo en memoria: un `add_principal` en caliente se
pierde al reiniciar. Para que conceder admin desde la tablet sirva de algo,
lo que se concede se guarda en **`data/admins.json`** (identificador
`license`, grupo, quien lo dio y cuando) y se reaplica automaticamente al
arrancar el recurso. Lo que tengas en el `server.cfg` no aparece en esa lista
y la tablet no lo toca nunca.

> `data/admins.json` esta en el `.gitignore`: contiene identificadores de
> jugadores reales y no debe subirse al repositorio.

Por eso `editPermissions` es el unico permiso que viene en `god`: quien pueda
usarlo puede darse y quitarse cualquier cosa, incluido dejarte fuera.

## Seguridad

Cada accion valida el ACE **en el servidor** antes de ejecutarse; la interfaz
solo oculta botones. Los nombres de item y modelo se comprueban contra
`ox_inventory:Items()` y `qbx_core:GetVehiclesByName()`: no se confia en nada
que llegue de la NUI. Las expulsiones, baneos y entregas de items quedan en
la consola del servidor.

## Estructura

```
config/shared.lua    permisos, categorias, teleports, climas, MLOs
data/peds.lua        lista de modelos de ped
client/actions.lua   noclip, camara, teleports, vehiculo (todo local)
client/main.lua      NUI, catalogo, comandos y callbacks
server/main.lua      validacion de ACE y todas las acciones con efecto real
web/                 interfaz (HTML/CSS/JS sin build)
```

## Creditos

- Miniaturas de peds: [wiki.rage.mp](https://wiki.rage.mp/wiki/Peds).
- Framework: [Qbox](https://github.com/Qbox-project) y
  [Overextended](https://github.com/overextended).
