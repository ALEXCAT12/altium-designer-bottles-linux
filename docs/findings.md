# Hallazgos del debugging

Registro de los errores encontrados y cómo se descartaron. Útil si una actualización de Altium o de Bottles rompe la configuración.

## 1. `SHIM_NOVERSION_FOUND`

El navegador se abría con una URL de Microsoft .NET Framework:

```
sbp=AppLaunch2&o1=SHIM_NOVERSION_FOUND&version=(null)&processName=X2.EXE&shimver=4.0.30319.0
```

Causa: `X2.exe.config` / `X2.runtimeconfig.json` de Altium 26.12.2 piden .NET 10:

```json
{ "tfm": "net10.0", "rollForward": "Disable",
  "frameworks": [
    { "name": "Microsoft.NETCore.App", "version": "10.0.10" },
    { "name": "Microsoft.WindowsDesktop.App", "version": "10.0.10" }
  ] }
```

El runtime está incluido en `AD26/System/DotNet/Runtime` (`host/fxr/10.0.10`, `shared/Microsoft.NETCore.App/10.0.10`, `shared/Microsoft.WindowsDesktop.App/10.0.10`). Se fijó `DOTNET_ROOT` apuntando a esa carpeta.

## 2. Deadlock `loader_section`

```
err:sync:RtlpWaitForCriticalSection section .../ntdll/loader.c: loader_section
wait timed out in thread ..., blocked by ..., retrying (60 sec)
```

`DXP_Startup.log` se quedaba en `Before security initialize` (versiones anteriores) o ni llegaba a escribir (26.12.2). Se descartaron, uno por uno:

- los shims `cmd.exe` / `SHFolder.dll` dentro de `AD26`;
- `LD_PRELOAD` (fd guard + XRandR + zero-size);
- `SteamAppId=altium` y `VK_ADD_IMPLICIT_LAYER_PATH`;
- ejecutar fuera del sandbox de Flatpak con el mismo prefix;
- cambiar de Wine 11.0 (soda) a Wine 11.22 (Kron4ek).

El deadlock desapareció al fijar `WINEDLLOVERRIDES=mscoree=b`.

## 3. `mscoree=d` vs `mscoree=b`

El repo `lazy-jubei/altium-wine` usa:

```bash
WINEDLLOVERRIDES="mscoree,mshtml=d" wine wineboot --init
```

solo al **crear** el prefix, para evitar que Wine instale .NET Framework/Mono. Aplicarlo al **ejecutar** Altium produce:

```
err:module:fixup_imports_ilonly mscoree.dll not found,
IL-only binary L"System.Runtime.dll" cannot be loaded
err:virtual:virtual_setup_exception stack overflow 4672 bytes
```

`mscoree=native` (dejado por la dependencia `dotnet48` de Bottles) producía el `SHIM_NOVERSION_FOUND`. El valor correcto para esta versión es **`mscoree=b`**.

## 4. Procesos huérfanos

Luego de varias pruebas quedaron dos `X2.EXE` y dos `wineserver` sobre el mismo `WINEPREFIX`. Bottles advierte que eso corrompe el registry. Antes de relanzar hay que matar todos los procesos cuyo `/proc/<pid>/environ` contenga `WINEPREFIX=<botella>`. El lanzador incluido lo hace automáticamente.

## 5. Avisos benignos

- `ERROR: ld.so: object ... altium_fd_guard.so ... wrong ELF class: ELFCLASS64: ignored` — el instalador tiene procesos de 32 bits; los filtros de 64 bits se ignoran ahí.
- `err:wineboot:process_run_key Error running cmd L"C:\windows\system32\winemenubuilder.exe -a -r" (2)` — no impide el arranque.
- `err:ntdll:NtQueryInformationToken Unhandled token information class TokenUserClaimAttributes` — ruido de Wine con WebView2.
- `D3D9: Hiding actual GPU ... AMD Radeon RX 6700 XT` — compatibilidad de DXVK; el dispositivo Vulkan real es la Iris Xe.
- `fd-guard ... not its own thread's pipe` — logs informativos del filtro de descriptores.
