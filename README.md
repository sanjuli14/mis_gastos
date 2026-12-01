# Porket

App de control de ingresos y gastos. 100 % local: SQLite en el teléfono, sin internet ni cuentas.

## Descarga

Última versión: [Releases](https://github.com/sanjuli14/mis_gastos/releases/latest)

- `mis-balas.apk`: la mayoría de teléfonos (64 bits).
- `mis-balas-32bits.apk`: teléfonos antiguos si el anterior no instala.

## Versión web

[sanjuli14.github.io/mis_gastos](https://sanjuli14.github.io/mis_gastos/): los datos se guardan solo en ese navegador. Funciones del teléfono como marcar códigos USSD no están disponibles en la web.

## Publicar una versión

1. Sube la versión en `pubspec.yaml` (`version: X.Y.Z+N`, el build `N` siempre mayor) y en `lib/core/app_info.dart`.
2. Añade en `CHANGELOG.md` la sección `## X.Y.Z` con las novedades: la app las muestra en **Ajustes → Actualizaciones** y el workflow no publica sin ella.
3. En GitHub: **Actions → Deploy → Run workflow** sobre `main`. Publica la Release con los APK y después la web en GitHub Pages (rama `gh-pages`).

El workflow firma con el keystore guardado en los secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` y `ANDROID_KEY_PASSWORD`.

## Fases

| Fase | Qué incluye | Archivos |
| --- | --- | --- |
| 1. Base | Paleta, tema, formatos (es), modelos, SQLite, estado global, repeticiones | `lib/core/`, `lib/data/`, `lib/state/` |
| 2. Navegación | Barra inferior (Inicio, Ingresos, Gastos, Gráficos) + botón central "+" con hoja | `lib/ui/shell.dart` |
| 3. Inicio | Bienvenida (nombre, moneda, avatar), balance del mes, totales, comparación 6 meses, historial | `home_page.dart`, `onboarding_page.dart` |
| 4. Añadir/editar | Teclado numérico, categoría, etiqueta, fecha, repetir y fin de repetición, pantalla de éxito, detalle con editar/eliminar/detener serie | `movement_form_page.dart`, `success_page.dart`, `movement_detail.dart` |
| 5. Ingresos / Gastos / Gráficos | Barras por mes (toca un mes), desglose por categoría, historial del mes, resumen anual, balance acumulado, tabla mensual, historial completo con búsqueda | `type_page.dart`, `charts_page.dart`, `movements_page.dart` |
| 6. Ajustes | Perfil y moneda, categorías (crear/editar/borrar), respaldo por portapapeles, borrar datos | `settings_page.dart`, `categories_page.dart` |
| 7. Calidad | Pruebas de lógica y de flujo, iconos del launcher | `test/` |

## Paleta

Base neutra: `#FFFFFF` tarjetas · `#DBD8CD` cabeceras · `#3F3F3F` texto · `#6A6E74` texto secundario.

Acentos (gráficos, categorías, botones): `#463AF9` botones e ingresos · `#DF8D4B` gastos · `#C9323C` montos de gastos · `#603F8B` avatar y ahorro · `#DA890F` · `#524C78` · `#B30C11` borrar · `#D4C1B1`.

Fuente: Outfit (incluida en `assets/fonts`). Icono: `assets/porket.png` (cerdo).

## Comandos

```bash
flutter run
flutter test
flutter test test/screens --run-skipped --update-goldens   # capturas en test/screens/out/
dart run flutter_launcher_icons                            # regenera iconos
```
