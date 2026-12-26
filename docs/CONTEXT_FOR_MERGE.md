# RevolverTG (`TG_newMODE`) — Контекст проекта для объединения идей

Этот документ написан так, чтобы разработчик или AI-агент мог быстро понять архитектуру, визуальные концепции, контракты синхронизации и конкретные файлы, из которых можно перенести или объединить фишки в один общий клиент-мод Telegram.

> **Важно:** это **реальный клиент-мод Telegram** (MTProto 2.0 через `grammers-client`), а не отдельный мессенджер. Сессия Telegram никогда не покидает устройство пользователя; отдельный `tg-sync-server` синхронизирует только визуальную кастомизацию.

---

## 1. Главные визуальные фишки (с референсами)

### A. Карусель-револьвер (`RevolverChatList.qml`)
- **Идея:** вместо скучного плоского списка чатов — 3D-лента стеклянных капсульных карточек, выстроенных по вертикальной дуге.
- **Производительность (O(1)):** вместо `Repeater { model: chatModel }` (который съедал `813 MB` RSS на 1500 чатах) используется **фиксированный пул из 9 переиспользуемых слотов** (`offset = -4..+4`). Поиск по 1500 чатам занимает **~7.4 ms**.
- **Ключевые детали:**
  - Поиск чатов расположен **сверху** в одной строке с круглыми кнопками меню (`profile`) и переноса панели (`swap`).
  - Нет фейковых/обрезанных карточек-заглушек: лента автоматически центрируется при старте и масштабирует высоту карточек под высоту окна (`effectiveCardH`).
  - При переносе панели вправо (`sidebarSide === "right"`) дуга, верхние кнопки и тонкие `3px` засечки позиции **зеркалируются**.
  - Параметры для пользователя: `revolverCurve`, `revolverScaleTaper`, `revolverTilt`, `revolverCardHeight`, `revolverRadius`, `revolverSpacing`, `revolverOffsetX`.
- Скриншоты: [`01_liquid_glass_dark_revolver.png`](screenshots/01_liquid_glass_dark_revolver.png), [`02_liquid_glass_light_revolver.png`](screenshots/02_liquid_glass_light_revolver.png), [`05_revolver_matte_frames.png`](screenshots/05_revolver_matte_frames.png).

### B. iOS 26 Liquid Glass (`app/shaders/liquid_glass.frag` + `GlassPanel.qml`)
- **Архитектура (60 FPS без тормозов):** в [`Main.qml`](../app/qml/Main.qml) рендерится **один общий** half-resolution слой размытых живых обоев (`MultiEffect` → `ShaderEffectSource` `liquidBackdropTex`). Каждая стеклянная панель (`GlassPanel.qml`) сэмплирует свой экранный прямоугольник через `mapToItem(win.liquidCoordItem, 0, 0)`.
- **GLSL-шейдер (`liquid_glass.frag.qsb`, собран через Qt Shader Baker для GLSL ES / OpenGL / HLSL / Metal):**
  - SDF rounded-box (`sdRoundedBox` + аналитическая нормаль `sdRoundedBoxGrad`) с гладким сглаживанием границ.
  - **Оптическое преломление кромки** по принципу линзы Снеллиуса (`bezel = clamp(min(w, h) * 0.28, 7.0, 28.0)`) — центр остаётся идеально резким для текста.
  - Лёгкая **микродисперсия** (разделение R/G/B каналов на кромке).
  - Буст насыщенности (`1.20–1.24`), тёмный дымчатый тинт (`Dark`) или жемчужный молочный тинт (`Light`).
  - Двухсторонний **блик Френеля** (яркий верхний левый + мягкое отражение снизу справа) и тонкий верхний внутренний блик мениска.
  - Фолбэк в чистый матовый режим при `liquidGlassEnabled = false`.
- **Динамическое отслеживание при анимациях:** свойство `glassTrack` (привязывается к `currentIndexFloat` в барабане и `drawerTx.x` в шторке настроек) обновляет координаты сэмплирования без постоянного 100%-го CPU-опроса в простое.
- **Скругление вложенных элементов:** единый параметр `theme.controlRadius` (`4..28 px`, в пресетах Liquid Glass — `24 px`), применяемый через `Math.min(height / 2, theme.controlRadius)` ко всем кнопкам, иконкам шапки, пилюлям, полям ввода и реакциям.
- Скриншоты: [`01_liquid_glass_dark_revolver.png`](screenshots/01_liquid_glass_dark_revolver.png), [`02_liquid_glass_light_revolver.png`](screenshots/02_liquid_glass_light_revolver.png), [`03_liquid_glass_light_classic.png`](screenshots/03_liquid_glass_light_classic.png), [`04_liquid_glass_light_settings.png`](screenshots/04_liquid_glass_light_settings.png).

### C. Тёмная / светлая тема и прозрачные сообщения (`ThemeEngine`)
- `colorScheme` (`"dark"` | `"light"`), `isLight`, `toggleColorScheme()` (иконка солнца/луны в шапке и настройках, горячая клавиша `Ctrl+Shift+T`).
- Семантические токены `uiSurface`, `uiSurfaceAlt`, `uiBorder`, `uiText`, `uiTextMuted`, `uiAccentBtnBg`, `uiAccentBtnFg` автоматически переключаются во всех компонентах.
- 8 готовых пресетов: `Liquid Glass Dark`, `Liquid Glass Light`, `Rei Glass`, `Sakura Glass`, `Snow Light`, `Прозрачные баблы` (`0%` opacity с мягкой тенью для читаемости текста прямо поверх обоев), `Obsidian Aurora`, `Cyber Grid`.
- Скриншот 0% прозрачности: [`11_transparent_bubbles.png`](screenshots/11_transparent_bubbles.png).

### D. Кастомная карточка профиля (`ProfileCardModal.qml`, `AvatarBadge.qml`, `StatusBadge.qml`)
- **Отказ от стандартного синего фона Telegram:** собственный цвет/градиент/картинка карточки, прозрачность и blur.
- **Баннер профиля:** статичное фото, GIF/APNG или видео MP4/WebM (метка `Live`).
- **Рамки поверх аватарки (стиль Steam / Discord) — [`AvatarBadge.qml`](../app/qml/components/AvatarBadge.qml):**
  - 6 встроенных векторных/анимированных пресетов (`QtQuick.Shapes`): `corners` (тактические скобы), `orbit` (наклонная орбита со спутником), `cyber` (октагон), `aurora` (вращающиеся двухцветные дуги), `halo` (нимб), `crystal` (двойное кольцо с гранями).
  - Либо **загруженная пользователем PNG/APNG/GIF/WebP рамка** поверх аватарки (`1.34×` размера).
- **Статус рядом с именем (стиль TG Premium) — [`StatusBadge.qml`](../app/qml/components/StatusBadge.qml):** эмодзи/текст ИЛИ загруженная картинка/GIF/WebP (`status_image_url`).
- **Чипы профиля:** трек (`deftones-sl..` с иконкой диска), произвольный бейдж/баланс (`баланс: 7.4 gram`), шрифтовое био (`Georgia` / моноширинный / `Inter`), кнопка `Опубликовать` и `Применить тему` (для профиля собеседника).
- Скриншоты: [`07_profile_card_frame.png`](screenshots/07_profile_card_frame.png), [`08_profile_meadow_banner.png`](screenshots/08_profile_meadow_banner.png).

### E. Гибкое пространство и дизайн-система
- **Перетаскиваемый разделитель ширины** между списком чатов и чатом (`double-click` сбрасывает на авто) + переключение стороны панели **слева ↔ справа** (`Ctrl+Shift+S`).
- **Анимации:** одна кривая `Easing.OutCubic`, `120–240 ms`, без bounce, только `opacity` + `transform`/`scale`.
- **Чистая иконография:** монохромный векторный набор [`Icon.qml`](../app/qml/components/Icon.qml) (`QtQuick.Shapes`, stroke `1.5`, стиль Lucide). Дизайн вычищен по принципам [unslop](https://github.com/heydamir/unslop) (Damir Sokolovsky, `@heydamir`, CC BY 4.0).

---

## 2. Протокол синхронизации кастома (`tg-sync-server`)

Чтобы каждый пользователь мода видел кастом другого без использования Telegram API для хранения тем:
- **Стек:** Rust `axum 0.8` + `SQLite` (WAL) + `WebSocket` (`/v1/ws`).
- **Авторизация без утечки TG-сессии:** локальный ключ устройства **Ed25519** (`core/src/crypto.rs`). Подписываются `PUT /v1/profiles/{tg_user_id}` и публикация тем.
- **Поля `UserCustomization` (`sync-server/src/db.rs`):**
  - Баннер и фон: `banner_url`, `banner_is_animated`, `profile_bg_url`, `profile_bg_color`, `profile_bg_gradient_end`, `profile_bg_opacity`, `profile_bg_blur`
  - Имя, статус и рамка: `name_color`, `status_emoji`, `status_image_url`, `avatar_frame_preset`, `avatar_frame_url`, `avatar_ring_color`, `avatar_ring_style`
  - Контент: `bio_text`, `bio_font`, `bio_color`, `track_title`, `track_artist`, `track_url`, `custom_badge_text`, `custom_badge_color`
  - Тема чата: `theme_json` (произвольный JSON, предпросмотр по кнопке «Его тема» / «Применить тему»)
- **Эндпоинты:**
  - `GET /health`
  - `GET /v1/profiles/{id}`, `POST /v1/profiles/batch`, `PUT /v1/profiles/{id}`
  - `POST /v1/media` / `POST /v1/media/raw` (лимит 16 MB, проверка magic bytes, SHA-256 дедупликация, `Cache-Control: immutable`)
  - `GET /v1/themes/community`, `POST /v1/themes/community`
  - `GET /v1/ws` (live-рассылка `profile_updated` / `profile_deleted`)

---

## 3. Реальный Telegram и авторизация

- **`core/` (Rust `libtgcore.so`, C ABI `core/include/tgcore.h`):** `grammers-client 0.12.0` (MTProto 2.0), кэш аватаров/медиа LRU 128 MB, стриминг обновлений, таймауты `15s` на авторизацию/запрос кода.
- **`app/src/mytelegramauth.h/.cpp`:** вход через официальный `my.telegram.org` (Telegram Web + код подтверждения, HTTP/1.1 + `Connection: close`, 12s watchdog, отмена запроса, парсер 2026 `data-copy` атрибутов + классический fallback, защита от цикла `/apps/create`).
- **`app/src/qrprovider.h/.cpp`:** pure-C++ QR-энкодер без внешних зависимостей.
- *Платформенное ограничение Telegram:* создание **нового** аккаунта через сторонний MTProto запрещено (`SIGN_UP_REQUIRED`), сначала нужна регистрация в официальном приложении.

---

## 4. Карта файлов для быстрого переноса/слияния

| Область | Файлы |
|---|---|
| GLSL Liquid Glass | `app/shaders/liquid_glass.frag`, `app/shaders/liquid_glass.frag.qsb`, `app/qml/components/GlassPanel.qml` |
| Движок тем и пресетов | `app/src/themeengine.h`, `app/src/themeengine.cpp` |
| Главное окно + splitter + shared blur | `app/qml/Main.qml` |
| Барабан-револьвер (O(1), 9 слотов) | `app/qml/components/RevolverChatList.qml` |
| Классический список + папки `+` | `app/qml/components/ClassicChatList.qml` |
| Чат, редактирование, поиск, эмодзи | `app/qml/components/ChatView.qml`, `app/qml/components/MessageBubble.qml` |
| Карточка профиля, рамки, статусы | `app/qml/components/ProfileCardModal.qml`, `app/qml/components/AvatarBadge.qml`, `app/qml/components/StatusBadge.qml` |
| Настройки (4 вкладки + темы сообщества) | `app/qml/components/SettingsDrawer.qml`, `app/qml/components/SliderRow.qml` |
| Медиаобои (IMG/GIF/MP4/WebM/shader) | `app/qml/components/MediaLayer.qml` |
| Монохромные векторные иконки | `app/qml/components/Icon.qml` |
| Вход (TG Web + API ID + QR) | `app/qml/components/LoginOverlay.qml`, `app/src/mytelegramauth.cpp`, `app/src/qrprovider.cpp` |
| Синхронизация (клиент + сервер) | `app/src/syncclient.cpp`, `sync-server/src/db.rs`, `sync-server/src/main.rs` |
| MTProto-ядро (C ABI для ПК + Android/iOS) | `core/src/*.rs`, `core/include/tgcore.h` |

---

## 5. Текущие бенчмарки (1500 чатов + 1000 сообщений, OpenGL, Liquid Glass вкл.)

| Метрика | RevolverTG | Стоковый Telegram Desktop |
|---|---:|---:|
| Размер бинарника (`App + libtgcore.so`) | **8.30 MB** | 266.30 MB (**32.1× меньше**) |
| Старт до первого кадра | **120.0 ms** | — |
| RSS (1500 чатов + 1000 сообщений) | **322.4 MB** | — |
| Поиск/фильтрация (1500 чатов) | **7.404 ms** | — |
| FPS / p95 frame time | **60.0 FPS / 17.09 ms** | — |

---

## 6. Что осталось допилить при объединении (honest TODO)

- **Реальная отправка вложений (фото/файлы/голосовые)** в `core/src/telegram.rs` (сейчас выбор файла через `FileDialog` полностью работает в превью-режиме; в живом MTProto показывает уведомление).
- **Серверная синхронизация реакций** (сейчас быстрые реакции хранятся локально в сессии чата).
- **Деплой `tg-sync-server`** на общий VPS / домен по HTTPS (`Dockerfile.sync` и `docker-compose.yml` уже готовы).
- **Пересборка под Android / iOS** из общего `core/` + `app/qml/` (см. [`scripts/build_android_plan.md`](../scripts/build_android_plan.md)).
- **Проверка живого входа** на аккаунте без rate-limit от `my.telegram.org`.
