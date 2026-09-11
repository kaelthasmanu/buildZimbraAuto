# buildZimbraAuto

Construcción automática de Zimbra FOSS para Ubuntu 24.04.

El workflow de GitHub Actions se ejecuta cuando se hace push de un commit a `main`. La versión se toma directamente de `ZIMBRA_VER` en `zimbra.ver`.

Para iniciar el build:

```bash
make release
```

El target `release` publica `main`, que inicia el build en Docker y crea o actualiza la GitHub Release `zimbra-foss-build-ubuntu-24.04/$(ZIMBRA_VER)` con el instalador `.tgz`, su checksum MD5 y su checksum SHA256.

Si ya existe una release para la misma versión, sus datos y assets se actualizan.
