# Imágenes de vehículos

La pestaña **Vehículos** busca una imagen por modelo en esta carpeta:

```
web/img/vehicles/<modelo>.png
```

El nombre del archivo tiene que ser exactamente el `model` de
`[qbx]/qbx_core/shared/vehicles.lua` en minúsculas. Por ejemplo:

```
adder.png
zentorno.png
police3.png
```

Si el archivo no existe, la tarjeta muestra un icono de coche en su lugar — no
hace falta rellenar los 901 modelos para que la tablet funcione.

Formatos admitidos por el `fxmanifest.lua`: `.png`, `.jpg`, `.webp`. Si usas
`.jpg` o `.webp` hay que cambiar la extensión en `web/js/app.js` (función
`vehicleTile`), que hoy pide `.png`.

Tamaño recomendado: 400×200 px, fondo transparente.

`_placeholder.png` es un PNG vacío de 8×8: solo está para que el patrón
`web/img/vehicles/*.png` del manifest siempre tenga una coincidencia y FiveM no
avise al arrancar. No lo borres a menos que añadas imágenes reales.
