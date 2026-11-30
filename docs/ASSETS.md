# Ассеты и бесплатные ресурсы

Что можно брать легально, что подходит под 2.5D low-poly на GT 620M, и чего избегать.
Правила импорта — в `assets/README.md`, бюджеты — в `ART.md`.
Фактические замены на CC0 Kenney — в `RESOURCE_REPLACEMENT.md`.

## Вердикт по арту

**KayKit + Quaternius + Kenney** закрывают ~80% стилизованной top-down MOBA.
Poly Haven и ambientCG — только для фона и материалов, не для героев.

## 3D-модели

| Источник | Лицензия | Коммерция | Что даёт | Осторожно |
|---|---|---|---|---|
| [KayKit](https://kaylousberg.itch.io) | CC0 | да | Ригованные анимированные персонажи, подземелья, единая палитра | 1–2k трис — ок; текстуры-атласы 1K |
| [Quaternius](https://quaternius.com) | CC0 | да | Лучшие монстры/крипы для джунглей и боссов | Некоторые «ultimate» паки 10–30k трис — проверять |
| [Kenney](https://kenney.nl/assets) | CC0 | да | Башни, стены, пропы, UI, звуки | Стиль «игрушечный», часть паков без рига |
| [Poly Pizza](https://poly.pizza) | CC0 (фильтр) | да | Быстрый поиск пропов | Качество разное, проверять исходную лицензию |
| [Sketchfab CC0](https://sketchfab.com/3d-models?features=downloadable) | CC0 | да | Статуи, декор, окружение | Много фан-арта и 50k+ трис; нужен ретопо |
| [Poly Haven](https://polyhaven.com) | CC0 | да | HDRI 1K, редкие пропы | Никаких 4K/8K HDRI на 1 ГБ VRAM |
| [ambientCG](https://ambientcg.com) | CC0 | да | Материалы пола/камня 1K | Normal maps на дальней земле не нужны |

## Персонажи и анимация

| Источник | Лицензия | Что даёт | Ограничения |
|---|---|---|---|
| [Mixamo](https://mixamo.com) | Adobe, коммерческое использование результата | Готовые клипы атаки/idle/смерти | Нельзя распространять сырые клипы и персонажей; только запекать на свою модель |
| Quaternius animated | CC0 | Анимации в GLB | Ретаргет вручную |
| Kenney Animated Characters | CC0 | Простейшие анимированные крипы | Очень низкий поли |
| [AccuRIG](https://actorcore.reallusion.com/accuRIG) | Free, результат коммерческий | Авториг своей модели | EULA Reallusion; ассеты Character Creator часто non-commercial |
| [VRoid](https://vroid.com/en/studio) | Своя модель, VRM-флаги | Аниме-портреты для диалогов | 10–20k трис + MToon — только для крупных планов |

Правило ретаргета: humanoid — через `SkeletonProfileHumanoid` + BoneMap; четвероногие и крылья — отдельный риг.

## UI и шрифты

| Источник | Лицензия | Что даёт |
|---|---|---|
| [Kenney UI Pack RPG](https://kenney.nl/assets/ui-pack-rpg-expansion) | CC0 | 9-slice рамки, кнопки, полосы |
| [game-icons.net](https://game-icons.net) | CC BY 3.0 | 4000+ иконок способностей; нужна атрибуция |
| [Inter](https://fonts.google.com/specimen/Inter) / [Cinzel](https://fonts.google.com/specimen/Cinzel) / [Barlow](https://fonts.google.com/specimen/Barlow) | SIL OFL 1.1 | UI / заголовки / цифры |

OFL: можно встраивать в игру, нельзя продавать сами TTF и использовать Reserved Font Names в изменённых версиях.

## Звук

| Источник | Лицензия | Что даёт | Ограничения |
|---|---|---|---|
| [Sonniss GDC](https://sonniss.com/gameaudiogdc) | Royalty-free | Профессиональные удары/магия/эмбиент | Нельзя распространять файлы отдельно и обучать AI |
| [freesound CC0](https://freesound.org/search/?f=license%3A%22Creative+Commons+0%22) | CC0 | UI, шаги, голоса | Качество разное, нужна нормализация |
| [OpenGameArt CC0](https://opengameart.org) | CC0 | Лупы, заклинания | Избегать CC BY-SA для закрытого проекта |
| [Pixabay Audio](https://pixabay.com/music/) | Pixabay License | Меню/трейлер | Нельзя распространять отдельно |
| Kenney Interface Sounds | CC0 | Клики, наведение, удары | — |

## Godot-плагины

| Плагин | Лицензия | Статус 4.7 | Решение |
|---|---|---|---|
| [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT | активен | **Брать** для диалогов |
| [Beehave](https://github.com/bitbrain/beehave) | MIT | GDScript, активен | **Брать** для AI крипов |
| [LimboAI](https://github.com/limbonaut/limboai) | MIT | GDExtension может отставать | Боссы, если Beehave мало |
| [Phantom Camera](https://github.com/ramokz/phantom-camera) | MIT | активен | Камера и катсцены |
| [GUT](https://github.com/bitwes/Gut) | MIT | активен | Юнит-тесты |
| [godot-ci](https://github.com/abarichello/godot-ci) | MIT | докер-образы отстают | Пин `4.7.2` |
| [Sentry Godot](https://github.com/getsentry/sentry-godot) | MIT | активен | Краши, требует кастомных шаблонов |
| [GodotSteam](https://github.com/GodotSteam/GodotSteam) | MIT | сборка под 4.7 не подтверждена | Только на этапе Steam |
| Jolt physics | MIT | **встроен в Godot 4.4+** | Не ставить расширение |
| Terrain3D | MIT | активен | Не нужно, арена — меш |

Квесты и SaveKit канонического maintained-репозитория не имеют — пишем свои `Resource` + сигналы (уже есть сейвы).

## Dev-инструменты

Blender (GPL, результат ваш), Krita (GPL), LibreSprite/Aseprite, Audacity, LMMS, Inkscape, Tiled (GPL), LDtk (MIT), Material Maker (MIT), RenderDoc (MIT).

## Бесплатные сервисы

GitHub Actions (2000 мин/мес private), itch.io, Discord, Steam Playtest (Steam Direct $100 за приложение), GitHub Releases, Cloudflare Pages, Sentry free (~5k ошибок/мес), PostHog/GameAnalytics free tier.
Аналитика на 1 ГБ VRAM стоит RAM/CPU — батчить события.

## Топ-12 «взять первым»

1. KayKit Adventurers + Dungeon — герои, крипы, пропы.
2. Kenney UI Pack RPG — HUD за день.
3. Quaternius monsters — джунгли и боссы.
4. Mixamo-клипы, запечённые на свой риг.
5. Sonniss GDC SFX — удары и магия.
6. Kenney Interface/Impact Sounds — UI и бой.
7. game-icons.net + Inter/Cinzel — иконки и шрифты.
8. Dialogue Manager — сюжет.
9. Beehave — AI крипов.
10. Phantom Camera — камера и катсцены.
11. GUT + godot-ci 4.7.2 — тесты и сборки.
12. Blender + Krita + HDRI 1K — пайплайн, хранить исходники.

## Не использовать

1. «Бесплатные» ассеты Unity/Unreal Store — лицензия запрещает использование вне движка.
2. Sketchfab CC BY-NC / editorial / фан-арт — нельзя коммерчески, часто нарушает IP.
3. Персонажи Mixamo и сырые FBX-клипы как ассеты — нарушение распространения.
4. Расширение godot-jolt — Jolt уже встроен.
5. Terrain3D и 4K/8K HDRI — смерть для 1 ГБ VRAM; запекать скайбокс и один меш арены.

## Лицензионные ловушки

- «Free» ≠ коммерческое; лицензия магазина движка ограничена этим движком.
- CC BY-NC и «editorial use» — запрет коммерции.
- CC BY-SA для аудио — производные должны быть под той же лицензией.
- Mixamo: только запекание на свою модель, без распространения библиотеки.
- Sonniss: без распространения файлов и AI-обучения.
- AI-ассеты: Steam требует раскрытия, itch — тега; чисто AI-работы могут не охраняться копирайтом.
- CC BY: title, author, source URL, license, changes — в `CREDITS` и в игре.
