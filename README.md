# RevolverTG (`TG_newMODE`)

Нативный сверхлёгкий клиент-мод для **настоящего Telegram** (протокол **MTProto 2.0**) с **полной неограниченной кастомизацией**, оптическим **Liquid Glass (iOS 26)**, **3D-каруселью «Револьвер»**, тёмной/светлой темами и синхронизацией кастомных профилей/тем между пользователями мода.

> **Для объединения проектов / AI-агентов:** полный технический и визуальный контекст (архитектура, шейдер, схема синхронизации, карта файлов, TODO) собран в [`docs/CONTEXT_FOR_MERGE.md`](docs/CONTEXT_FOR_MERGE.md).

## Скриншоты

| Liquid Glass Dark (Револьвер + поиск сверху) | Liquid Glass Light (Сакура + блик Френеля) |
| :---: | :---: |
| ![Liquid Glass Dark](docs/screenshots/01_liquid_glass_dark_revolver.png) | ![Liquid Glass Light](docs/screenshots/02_liquid_glass_light_revolver.png) |

| Классический режим (Light Liquid Glass) | Настройки (Тёмная / Светлая, Liquid Glass) |
| :---: | :---: |
| ![Classic Light](docs/screenshots/03_liquid_glass_light_classic.png) | ![Settings Light](docs/screenshots/04_liquid_glass_light_settings.png) |

| Револьвер (матовый режим + рамки) | Классический Sakura + рамки |
| :---: | :---: |
| ![Revolver Matte](docs/screenshots/05_revolver_matte_frames.png) | ![Classic Sakura](docs/screenshots/06_classic_sakura_frames.png) |

| Карточка профиля (рамка Steam/Discord) | Профиль (свой баннер + не голубой фон) |
| :---: | :---: |
| ![Profile Frame](docs/screenshots/07_profile_card_frame.png) | ![Profile Meadow](docs/screenshots/08_profile_meadow_banner.png) |

| 0% прозрачные сообщения | Вход через Telegram Web + код |
| :---: | :---: |
| ![Transparent Bubbles](docs/screenshots/11_transparent_bubbles.png) | ![Login TG Web](docs/screenshots/10_login_tg_web.png) |

## Ключевые особенности

- **Настоящий Telegram без Electron и тяжёлого `tdesktop`**
  - Вход через официальный `my.telegram.org` (вкладка `Через Telegram Web`: номер → код из чата Telegram → автоматическое получение личных `api_id`/`api_hash` → MTProto-вход по коду, 2FA или **QR-коду**), либо ручной ввод `API ID` / `API Hash`. Никаких чужих ключей в репозитории нет.
  - *Важно:* создание новых аккаунтов Telegram разрешает только в официальном мобильном приложении (`SIGN_UP_REQUIRED`).
- **UI на нативном Qt 6.12 / QML (GPU Scene Graph — OpenGL / Vulkan)**
  - Единая кодовая база под ПК и будущую сборку под **Android / iOS** (`core/` + `app/qml/`).
- **iOS 26 Liquid Glass** (`app/shaders/liquid_glass.frag.qsb` + [`GlassPanel.qml`](app/qml/components/GlassPanel.qml))
  - Один общий half-res слой размытых живых обоев на всё окно + GLSL-шейдер с SDF-скруглением, оптическим преломлением кромки, микродисперсией и двухсторонним бликом Френеля.
  - Единый параметр `controlRadius` (`4..28 px`, до полных кругов и капсул) для всех кнопок и элементов.
- **Тёмная и светлая тема** (`Ctrl+Shift+T`, кнопка солнца/луны в шапке и настройках).
- **Два режима списка чатов** (`Ctrl+L`, перенос панели **слева ↔ справа** по `Ctrl+Shift+S` + перетаскиваемый разделитель ширины):
  - **Револьвер** — O(1) виртуализированная 9-слотовая 3D-карусель с поиском **сверху**, зеркалированием кривой, настройкой наклона/масштаба/сдвига.
  - **Классический** — стеклянная панель со строкой поиска, inline-созданием папок (`+`), статусами и рамками аватарок.
- **Безграничная кастомизация** (`Ctrl+,`):
  - Обои всего окна: PNG / JPG / WebP / GIF / MP4 / WebM / процедурные шейдеры (`aurora`, `sakura`, `cyber`).
  - **0% прозрачные сообщения** прямо поверх обоев, 8 пресетов (`Liquid Glass Dark`, `Liquid Glass Light`, `Rei Glass`, `Sakura Glass`, `Snow Light`, `Прозрачные баблы`, `Obsidian Aurora`, `Cyber Grid`), экспорт/импорт JSON, каталог тем сообщества.
- **Своя карточка профиля (не голубой фон!)**:
  - Статический/анимированный баннер (IMG/GIF/MP4/WebM), свой фон карточки.
  - **Рамки поверх аватарки (Steam/Discord):** 6 встроенных пресетов (`corners`, `orbit`, `cyber`, `aurora`, `halo`, `crystal`) + загрузка своей PNG/APNG/GIF/WebP рамки.
  - **Статус-картинка / GIF рядом с именем (как в TG Premium)** или эмодзи/текст.
  - Чип трека, произвольный бейдж/баланс, шрифтовое био.
- **Синхронизация кастома между пользователями мода** (`tg-sync-server` — Rust `axum` + SQLite + WebSocket + Ed25519-подпись; сессия Telegram никогда не покидает устройство).
- **Расширенный чат:** редактирование (кнопка и `↑`), копирование, закрепление, быстрые реакции с пикером, поповер эмодзи, поиск по переписке (`Ctrl+F`), выбор файла (превью-режим), плавные `OutCubic`-анимации.

## Производительность (1500 чатов + 1000 сообщений, OpenGL, Liquid Glass вкл.)

- Размер бинарника (`RevolverTG + libtgcore.so`): **8.30 MB** vs **266.30 MB** у стокового Telegram Desktop (**32.1× меньше**)
- Старт до первого кадра: **120.0 ms**
- RSS: **322.4 MB**
- Поиск/фильтрация по 1500 чатам: **7.404 ms**
- **60.0 FPS** · p95 кадра **17.09 ms**

## Быстрый старт (Desktop Linux)

```bash
chmod +x scripts/build_desktop.sh
./scripts/build_desktop.sh

# Живой Telegram
./build/RevolverTG

# Превью-режимы без входа
./build/RevolverTG --preview --preset liquid_dark --layout revolver
./build/RevolverTG --preview --preset liquid_light --layout revolver
./build/RevolverTG --preview --preset liquid_light --layout classic

# Локальный sync-сервер (в другом терминале или через docker compose up -d)
SYNC_BIND=127.0.0.1:8787 ./target/release/tg-sync-server
```

## Тесты и бенчмарки

```bash
cargo test --workspace
ctest --test-dir build --output-on-failure
python3 tests/test_e2e_sync.py
python3 tests/bench_compare.py
```

## Горячие клавиши

- `Ctrl+,` — настройки / студия кастомизации
- `Ctrl+L` — `Револьвер` ↔ `Классический`
- `Ctrl+Shift+S` — панель чатов `Слева` ↔ `Справа`
- `Ctrl+Shift+T` — `Тёмная` ↔ `Светлая` тема
- `Ctrl+F` — поиск по переписке
- `↑` (в пустом поле) — редактировать последнее сообщение
- `Esc` — закрыть окно / отменить редактирование

## Мобильная версия

План пересборки под Android / iOS: [`scripts/build_android_plan.md`](scripts/build_android_plan.md).

## Дизайн

Базовые принципы чистоты интерфейса взяты из [unslop](https://github.com/heydamir/unslop) (Damir Sokolovsky, `@heydamir`, CC BY 4.0).
