# Altium Designer 26 en Linux con Bottles

Documentación del experimento que logró **ejecutar Altium Designer 26.12.2 en Linux (Arch/Omarchy + Hyprland)** dentro de una botella de Bottles, sin máquina virtual, usando una GPU Intel Iris Xe.

## Resultado

 **Altium Designer 26.12.2 arranca y abre su interfaz** (License Management) dentro de Bottles, con renderizado por DXVK 3.1.1 sobre Vulkan/Mesa en una Intel Iris Xe.

 Para usar el diseñador completo hace falta seleccionar una licencia en la pestaña *License Management → Add License*. La cuenta de Altium 365 se autentica correctamente.

## Entorno donde se probó

| Componente | Versión |
|---|---|
| Sistema | Arch Linux / Omarchy, kernel `7.3.6-17-omarchy` |
| Escritorio | Hyprland (XWayland) |
| GPU | Intel TigerLake-LP GT2 Iris Xe (Mesa 26.2.7, Vulkan) |
| Bottles | 67.11 (Flatpak, `com.usebottles.bottles`) |
| Altium Designer | 26.12.2 (build 9) |
| Runner final | `kron4ek-11.22-staging` (Wine 11.22 Staging, WoW64) |
| Módulos Wine | Parcheados, del release `v1.5.21` de `lazy-jubei/altium-wine` |
| .NET | Runtime **.NET 10.0.10** incluido en el instalador de Altium |

## Referencias y créditos

Este experimento no habría funcionado sin estos proyectos. Todos son públicos y se usaron solo como referencia; el código ejecutado se revisó antes de aplicarlo.

| Proyecto | Qué aportó |
|---|---|
| [FaulknerMassimo/altium-on-linux](https://github.com/FaulknerMassimo/altium-on-linux) | El punto de partida: guía y script probados con **Altium 26 + Bottles Flatpak + Wine 11 + Hyprland + GPU Intel** (probado con 26.11.1). Aporta los *shims* `cmd.exe`/`start.exe` para el login OAuth, el proxy `SHFolder.dll`, la fuente Segoe UI (Selawik renombrado), los registry fixes, el Vulkan *present-wait layer* y los filtros `LD_PRELOAD` (fd guard, XRandR, zero-size). |
| [lazy-jubei/altium-wine](https://github.com/lazy-jubei/altium-wine) | Documenta Altium **26.12.2 con Iris Xe**. Aporta los módulos Wine parcheados (`d2d1`, `dwrite`, `gdiplus`, `winhttp`), el patrón `WINEDLLOVERRIDES=mscoree,mshtml=d` **solo al inicializar el prefix**, y la idea de fijar `DOTNET_ROOT`. |
| [aloisechristian/altium-on-linux-accel](https://github.com/aloisechristian/altium-on-linux-accel) | Referencia de rendimiento y de los effects de `dxvk.conf` (`dxgi.syncInterval = 0`, `numCompilerThreads`, etc.). No se ejecutó su instalador: exige Wine 11.22 del sistema y sobrescribe `xdg-open`, incompatible con Bottles Flatpak. |
| [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds) | Build **Wine 11.22 Staging WoW64** usado como runner personalizado de Bottles. |

También se consultó la [página oficial de descargas de Altium](https://www.altium.com/products/downloads) y el [registro de cambios de .NET](https://learn.microsoft.com/en-us/dotnet/) para interpretar el error `SHIM_NOVERSION_FOUND`.

## Procedimiento reproducido

### 1. Bottles y botella

```bash
flatpak install flathub com.usebottles.bottles
flatpak run --command=bottles-cli com.usebottles.bottles new \
  --bottle-name Altium --environment application --arch win64 --runner sys-wine-11.0
# Dar acceso al folder del instalador:
flatpak override --user --filesystem=$HOME/AltiumExperiment com.usebottles.bottles
```

Se instaló .NET Framework 4.8 con el gestor de dependencias propio de Bottles (el `winetricks dotnet48` genérico falló con `ShellExecuteEx failed: File not found`).

### 2. Arreglos del repo `altium-on-linux`

```bash
git clone https://github.com/FaulknerMassimo/altium-on-linux.git ~/altium-on-linux
cd ~/altium-on-linux
scripts/install.sh --dry-run   # siempre antes de aplicar
scripts/install.sh             # antes de instalar Altium
```

El script compila los shims con `clang`/`lld-link`, instala fuentes, importa registry y fija las variables de entorno de la botella. Se ejecuta **con Bottles cerrado**.

### 3. Instalación de Altium

Instalador oficial `AltiumDesignerSetup_26_12_2.exe` (~30 MB, descargado con cuenta de Altium). Se ejecuta desde Bottles:

```bash
flatpak run --command=bottles-cli com.usebottles.bottles run \
  -b Altium -e $HOME/AltiumExperiment/AltiumDesignerSetup_26_12_2.exe
```

En el asistente: aceptar EULA → **Sign In** en el navegador → elegir funcionalidades → **Next** → al terminar **desmarcar “Run Altium Designer”** y *Finish*. Después se vuelve a correr `scripts/install.sh` (segunda fase: shims dentro de la carpeta de Altium, login por navegador y entrada en el menú de programas).

### 4. ¿Por qué no arrancaba? (los tres problemas reales)

1. **El repo de referencia fue probado con 26.11.1**, que usa .NET Framework 4.8. El 26.12.2 trae `X2.runtimeconfig.json` con `tfm: net10.0` y `Microsoft.WindowsDesktop.App 10.0.10`. Wine mostraba `SHIM_NOVERSION_FOUND` y abría una página de soporte de .NET Framework.
2. **Deadlock del cargador de Wine**: `RtlpWaitForCriticalSection ... loader.c: loader_section ... blocked by ...`. Aparecía con Wine 11.0 (soda) y también con Wine 11.22 sin parchear. No era de `LD_PRELOAD`, `SteamAppId` ni la capa Vulkan.
3. **`mscoree` en `[d]`** (como sugiere el repo de altium-wine para *inicializar* el prefix) rompía los ensamblados IL-only: `fixup_imports_ilonly mscoree.dll not found, IL-only binary "System.Runtime.dll" cannot be loaded` y `stack overflow`.

### 5. La combinación que funcionó

```bash
# Wine 11.22 Staging como runner personalizado de Bottles
curl -fL -o ~/AltiumExperiment/downloads/wine-11.22-staging-amd64-wow64.tar.xz \
  https://github.com/Kron4ek/Wine-Builds/releases/download/11.22/wine-11.22-staging-amd64-wow64.tar.xz
echo 'eafe530ccdc188ffb00ee8dae962f16b29ff0602953b73b23c9ad3394286381a  ~/AltiumExperiment/downloads/wine-11.22-staging-amd64-wow64.tar.xz' | sha256sum -c -
RUNNERS=$HOME/.var/app/com.usebottles.bottles/data/bottles/runners
tar -xJf ~/AltiumExperiment/downloads/wine-11.22-staging-amd64-wow64.tar.xz -C "$RUNNERS"
mv "$RUNNERS/wine-11.22-staging-amd64-wow64" "$RUNNERS/kron4ek-11.22-staging"
flatpak run --command=bottles-cli com.usebottles.bottles edit -b Altium --runner kron4ek-11.22-staging

# Módulos parcheados de altium-wine v1.5.21 (d2d1, dwrite, gdiplus, winhttp)
# se copian tanto en drive_c/windows/system32 (y syswow64) como en
# $RUNNERS/kron4ek-11.22-staging/lib/wine/{x86_64,i386}-windows/

# Las dos variables decisivas:
flatpak run --command=bottles-cli com.usebottles.bottles edit -b Altium \
  --env-var 'DOTNET_ROOT=C:\Program Files\Altium\AD26\System\DotNet\Runtime'
flatpak run --command=bottles-cli com.usebottles.bottles edit -b Altium \
  --env-var 'WINEDLLOVERRIDES=mscoree=b'
```

`mscoree=b` (builtin de Wine) es la pieza clave: ni `native` (daba `SHIM_NOVERSION_FOUND`) ni `d` (daba `IL-only ... not found`).

### 6. Configuración final de la botella

```yaml
Arch: win64
Environment: Application
Runner: kron4ek-11.22-staging
Windows: win10
Environment_Variables:
  DOTNET_ROOT: 'C:\Program Files\Altium\AD26\System\DotNet\Runtime'
  DOTNET_SYSTEM_GLOBALIZATION_USENLS: '1'
  LD_PRELOAD: <fd_guard>:<xrandr_filter>:$LIB/<zero_size>
  SteamAppId: altium
  VK_ADD_IMPLICIT_LAYER_PATH: <botella>/altium-on-linux/vulkan
  WINEDLLOVERRIDES: mscoree=b
```

## Lanzador

Incluido en [`examples/launch-altium.sh`](examples/launch-altium.sh) y [`examples/altium-designer.desktop`](examples/altium-designer.desktop). El lanzador:

- evita iniciar una segunda instancia sobre el mismo prefix;
- limpia procesos Wine huérfanos de la botella (un segundo `wineserver` corrompe el registry);
- restaura runner, `mscoree=b` y `DOTNET_ROOT` si alguien los cambió desde la GUI;
- ejecuta sin `timeout`, para que la app no se cierre a los pocos minutos.

En el equipo de prueba quedó instalado como `~/.local/share/applications/altium-designer.desktop` (“Altium Designer 26”) y `~/AltiumExperiment/launch-altium.sh`.

## Notas y advertencias

- Los logs muestran avisos no fatales: `wrong ELF class` de los `LD_PRELOAD` de 64 bits en procesos de 32 bits del instalador, ruido de `fd-guard`, `NtQueryInformationToken` y `winemenubuilder.exe`. No impiden el funcionamiento.
- El error `WineD3D`-related de D3D9 “Hide actual GPU / AMD Radeon RX 6700 XT” viene del propio Wine/DXVK para compatibilidad; el dispositivo Vulkan real detectado es la Iris Xe.
- Antes de volver a ejecutar `scripts/install.sh`, hay que cerrar Altium y esperar a que termine `wineserver`.


## Estado

Instalado, arrancado y con acceso directo funcionando. Pendiente únicamente de que el usuario elija su licencia dentro de Altium.


## Licencia

Doble licencia: **GNU GPL v3.0 only** para scripts/escritorio y **GNU AGPL v3.0 only** para codigo Android. Consulta `LICENSE`, `LICENSE-GPL-3.0.txt` y `LICENSE-AGPL-3.0.txt`.
