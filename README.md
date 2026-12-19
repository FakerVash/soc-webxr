# SOC WebXR – Centro de Operaciones de Seguridad (Godot 4)

Sala SOC 3D ligera (renderer **Compatibility / WebGL2**) con 6 estaciones de analista, un VideoWall central de alertas de red y soporte WebXR (Meta Quest / móvil). Fuera de RV funciona en modo ventana (arrastrar con ratón/dedo, teclas WASD/flechas, Q/E para girar, **C** cambia el color del VideoWall).

## Roles del grupo

| Rol | Integrante | Responsabilidad |
|---|---|---|
| Líder / Integración Git | | Repositorio, ramas, merge, GitHub Pages |
| Modelado 3D / Escena | | `escenas/`, `modelos/` |
| Scripting WebXR | | `scripts/webxr_soc.gd` |
| Materiales / Texturas | | `texturas/`, materiales (`MatVideoWall`, etc.) |
| QA / Rendimiento | | Pruebas en Quest y móvil, FPS |
| Documentación | | README, presentación |

## Convenciones

- Carpetas en minúsculas, sin espacios ni tildes: `escenas/`, `scripts/`, `modelos/`, `texturas/`.
- Archivos en `snake_case` (`estacion_soc.tscn`, `webxr_soc.gd`); nodos en `PascalCase`.
- Solo rutas `res://` (nunca rutas absolutas). Comprobar con:
  `grep -rnE '(/home/|/Users/|[A-Za-z]:\\)' --include=*.tscn --include=*.tres .`
- Escena principal: `res://escenas/soc_principal.tscn`. Objeto reutilizable: `escenas/estacion_soc.tscn`.
- Material del VideoWall: `MatVideoWall` (nodo `VideoWall/Pantalla`, cambiar `albedo_color` y `emission`).
- No subir `.godot/` ni `build/` (ver `.gitignore`).

## Exportar a Web

1. Godot 4.3+ → *Editor > Manage Export Templates* → instalar plantillas.
2. *Project > Export*: el preset **Web** ya está en `export_presets.cfg` (`Thread Support` desactivado, destino `build/web/index.html`).
3. Pulsa **Export Project…**, deja **Export With Debug** activado, guarda en `build/web/index.html`.
   Por terminal: `mkdir -p build/web && godot --headless --export-debug "Web" build/web/index.html`

## Publicar en GitHub Pages (carpeta `docs/`)

```bash
rm -rf docs && mkdir -p docs
cp -r build/web/. docs/
touch docs/.nojekyll
git add -A
git commit -m "Publicar build web"
git push origin main
```

En GitHub: *Settings > Pages > Source: Deploy from a branch > Branch `main` / carpeta `/docs`*. La URL (HTTPS) será `https://<usuario>.github.io/<repositorio>/`. Como `build/` está ignorado, `docs/` sí se versiona.
Abre esa URL en el navegador de Meta Quest y pulsa **Entrar en RV**.

> Nota: el `.gitignore` excluye `build/`, por eso `docs/` es la copia publicada.
