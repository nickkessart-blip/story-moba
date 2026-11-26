# Сборка Windows-билда

## 1. Шаблоны экспорта

Godot 4.7.2 → Editor → **Manage Export Templates** → Download and Install.
Или вручную: `Godot_v4.7.2-stable_export_templates.tpz` из GitHub Releases,
распаковать в `%APPDATA%\Godot\export_templates\4.7.2.stable\`.

Без шаблонов `--export-release` падает с «No export template found».

## 2. Пресет

Editor → Project → Export → Add… → **Windows Desktop**, затем:

| Параметр | Значение |
|---|---|
| Architecture | x86_64 |
| Embed PCK | on (один .exe) |
| Icon | `res://build/icon.ico` (16–256) |
| Product name | Story MOBA |
| Company | (свой) |
| File version | `0.3.0.0` |
| Product version | `0.3.0` |

Сохранить как `export_presets.cfg` (коммитить, без секретов).

## 3. Сборка

```powershell
& 'C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64_console.exe' `
  --headless --path . --export-release "Windows Desktop" build/win/StoryMoba.exe
```

Проверить: запуск без редактора, меню → лагерь → миссия, сохранение, выход.

## 4. Что приложить к билду

- `SHA256SUMS.txt` (`Get-FileHash -Algorithm SHA256`).
- `README` с управлением и known issues.
- `LICENSE`, `ATTRIBUTION.md`, `CREDITS` (ассеты, шрифты, музыка).
- ZIP для itch/Discord; Inno Setup — для публичного релиза.

## 5. Подпись (опционально)

Unsigned → предупреждения SmartScreen. OV-сертификат ~200–400 USD/год,
EV — дороже. Не использовать упаковщики вроде UPX без причины.
Публиковать SHA-256 и отправлять ложные срабатывания в Microsoft Defender.

## 6. Перед публикацией

- `verify.bat` и CI зелёные.
- Прогон 15 минут на GT 620M: 720p, 30+ fps, без блокеров.
- Сохранение и загрузка, возврат в лагерь, смена скина.
- Known issues с обходами.
