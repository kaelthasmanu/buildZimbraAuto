# buildZimbraAuto

Construcción automática de Zimbra FOSS para Ubuntu 24.04.

El workflow de GitHub Actions se ejecuta cuando se hace push de un commit a `main`. La versión se toma directamente de `ZIMBRA_VER` en `zimbra.ver`.

Para iniciar el build:

```bash
make release
```

El target `release` publica `main`, que inicia el build en Docker y crea o actualiza la GitHub Release `zimbra-foss-build-ubuntu-24.04/$(ZIMBRA_VER)` con el instalador `.tgz`, su checksum MD5 y su checksum SHA256. También se puede iniciar el workflow manualmente desde GitHub Actions.

El contenedor instala las dependencias del builder oficial antes de compilar. El workflow detiene la publicación si el build no genera exactamente un instalador `zcs-*.tgz`, para evitar subir un artefacto ambiguo.

Para compilar directamente en una máquina Ubuntu compatible con el builder:

```bash
sudo ./build.sh
```

La opción `--skip-build` prepara el builder y sus dependencias sin iniciar la compilación. El script debe ejecutarse en Ubuntu y guarda sus archivos de trabajo junto al propio `build.sh`.

Si ya existe una release para la misma versión, sus datos y assets se actualizan.
