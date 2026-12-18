# buildZimbraAuto

Construcción automática de Zimbra FOSS para Ubuntu 24.04.

El workflow de GitHub Actions se ejecuta al hacer push a `main` o manualmente desde GitHub Actions. Lee la versión desde `ZIMBRA_VER` en `zimbra.ver`, compila Zimbra dentro de Docker y publica la imagen `ghcr.io/kaelthasmanu/zimbra:<versión>` en GHCR, además de la etiqueta `latest`. También crea o actualiza la GitHub Release con el instalador `.tgz` y sus checksums MD5 y SHA256.

Para iniciar el workflow, publica los cambios en `main`:

```bash
make release
```

## Ejecutar Zimbra con Docker Compose

> **Experimental y sin soporte oficial de Zimbra.** La imagen es mononodo y empaqueta el instalador FOSS generado por este repositorio. Requiere un host Linux con Docker Compose, al menos 8 GB de RAM, 4 CPU y espacio suficiente para la imagen y los buzones. El primer arranque ejecuta la configuración inicial y puede tardar varios minutos.

El workflow necesita permiso `packages: write` para publicar en GHCR y el secret `ZIMBRA_BUILD_SSH_KEY` con una clave SSH privada que pueda leer los repositorios públicos de Zimbra en GitHub, ya que el proceso upstream clona código por SSH. Configura una clave dedicada desde **Settings → Secrets and variables → Actions**; no la guardes en el repositorio. El paquete publicado se llama `zimbra` y cada compilación usa automáticamente el tag de `ZIMBRA_VER`, por ejemplo `ghcr.io/kaelthasmanu/zimbra:10.1.21`. La imagen incluye la etiqueta OCI `org.opencontainers.image.source` para vincularla con este repositorio.

Si `zimbra` ya fue creado por un intento anterior o desde la línea de comandos, abre **GitHub → tu perfil → Packages → zimbra → Package settings → Manage Actions access** y añade `kaelthasmanu/buildZimbraAuto`. Esta vinculación es necesaria una sola vez para que `GITHUB_TOKEN` pueda publicar el paquete. Después de la primera publicación correcta, cambia la visibilidad del paquete a **Public** en GitHub Packages para permitir descargas sin autenticación. Si lo mantienes privado, autentícate en GHCR antes de hacer `docker compose pull`.

1. Descarga este repositorio y prepara la configuración:

   ```bash
   cp .env.example .env
   mkdir -p secrets
   openssl rand -hex 24 > secrets/admin_password
   chmod 600 secrets/admin_password
   ```

2. Edita `.env`: configura `ZIMBRA_HOSTNAME` con el FQDN del servidor, `ZIMBRA_DOMAIN` con el dominio de correo y `TZ` con una zona horaria válida. La imagen se selecciona automáticamente como `ghcr.io/kaelthasmanu/zimbra:${ZIMBRA_VER}` leyendo [zimbra.ver](/Users/manuel/Desktop/Projects/buildZimbraAuto/zimbra.ver). Para ejecutar otra versión, cambia únicamente `ZIMBRA_VER` en ese archivo. El FQDN debe tener registros DNS A y MX correctos antes de iniciar el servicio. Configura también el PTR (DNS inverso) en tu proveedor de IP.

3. Abre en el firewall del host y del proveedor los puertos publicados en [compose.yaml](/Users/manuel/Desktop/Projects/buildZimbraAuto/compose.yaml): SMTP `25`, HTTP/HTTPS `80/443`, POP `110/995`, IMAP `143/993`, SMTP submission `465/587`. El panel administrativo `7071` solo queda publicado en `127.0.0.1`; para acceder remotamente, usa un túnel SSH al host.

4. Descarga y arranca la imagen:

   ```bash
   bash ./compose.sh pull
   bash ./compose.sh up -d
   bash ./compose.sh logs -f zimbra
   ```

   Webmail: `https://<ZIMBRA_HOSTNAME>`. El usuario administrador es `admin@<ZIMBRA_DOMAIN>` y la contraseña está en `secrets/admin_password`.

Los volúmenes nombrados conservan configuración, base de datos, índices, buzones, redo logs, backups y logs entre recreaciones del contenedor. No elimines esos volúmenes si necesitas conservar el correo. Antes de usarlo con datos reales, prueba restauración de backups, entrega de correo, certificados TLS y DNS desde un host Linux dedicado. No se recomienda ejecutar el servidor de correo en Docker Desktop ni exponer el panel administrativo a Internet.

### Entorno local de pruebas

El entorno de prueba separado usa [compose.test.yaml](/Users/manuel/Desktop/Projects/buildZimbraAuto/compose.test.yaml) y CoreDNS. Define una zona privada con:

```text
mail.zimbra.test A 172.30.0.10
zimbra.test MX 10 mail.zimbra.test
172.30.0.10 PTR mail.zimbra.test
ldap.zimbra.test A 172.30.0.20
172.30.0.20 PTR ldap.zimbra.test
```

No publica el puerto DNS en macOS ni modifica su configuración DNS. Solo el contenedor Zimbra consulta el DNS auxiliar `172.30.0.53`. Sus volúmenes y red tienen nombres exclusivos de prueba.

Para preparar la prueba sin reutilizar una configuración real:

```bash
cp .env.test.example .env
mkdir -p secrets
openssl rand -hex 24 > secrets/admin_password
chmod 600 secrets/admin_password
bash ./compose-test.sh config
bash ./compose-test.sh pull
bash ./compose-test.sh up -d
bash ./compose-test.sh ps
bash ./compose-test.sh logs -f dns zimbra
```

El wrapper rechaza cualquier dominio distinto de `zimbra.test`. Para acceder desde macOS, añade manualmente —sin que el proyecto lo haga automáticamente— esta línea a `/etc/hosts`:

```text
127.0.0.1 mail.zimbra.test zimbra.test
```

Después de levantar el entorno, verifica desde el contenedor DNS y desde Zimbra:

```bash
bash ./compose-test.sh exec dns /coredns -version
bash ./compose-test.sh exec zimbra getent hosts mail.zimbra.test
bash ./compose-test.sh exec zimbra getent hosts zimbra.test
bash ./compose-test.sh exec zimbra getent hosts ldap.zimbra.test
bash ./compose-test.sh exec ldap ldapsearch -x -H ldap://localhost:389 \
  -D cn=admin,dc=zimbra,dc=test -w admin \
  -b ou=people,dc=zimbra,dc=test '(objectClass=inetOrgPerson)' uid mail
```

El servicio LDAP de prueba está disponible para Zimbra como `ldap://ldap.zimbra.test:389`.
Usa `cn=admin,dc=zimbra,dc=test` con contraseña `admin` para búsquedas administrativas.
El LDIF crea las cuentas `alice`, `bob` y `carol` bajo
`ou=people,dc=zimbra,dc=test`; sus contraseñas de prueba coinciden con sus nombres de
usuario. Estas credenciales son únicamente para el entorno local y no deben reutilizarse.

El certificado HTTPS generado por Zimbra será normalmente autofirmado en esta prueba; el navegador puede mostrar una advertencia aunque el servicio HTTPS esté operativo. Para detener únicamente este entorno:

```bash
bash ./compose-test.sh down
```

## Compilación local

El builder instala las dependencias del builder upstream antes de compilar. El workflow detiene la publicación si el build no genera exactamente un instalador `zcs-*.tgz`.

Para compilar directamente en una máquina Ubuntu compatible con el builder:

```bash
sudo ./build.sh
```

La opción `--skip-build` prepara el builder y sus dependencias sin iniciar la compilación. El script debe ejecutarse en Ubuntu y guarda sus archivos de trabajo junto al propio `build.sh`.

## License & Legal

The original source code and configuration in this repository are licensed
under the [MIT License](LICENSE).

This project builds and packages Zimbra FOSS and other third-party software.
Those components are not relicensed under MIT; their respective licenses,
copyright notices, and distribution requirements apply.

- Community build; not an official Zimbra or Synacor binary
- No warranty of MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, or
  NON-INFRINGEMENT
- Zimbra and Zimbra Collaboration Suite are trademarks of their respective
  owners

This project is independently maintained and is not affiliated with or
endorsed by Zimbra or Synacor.
