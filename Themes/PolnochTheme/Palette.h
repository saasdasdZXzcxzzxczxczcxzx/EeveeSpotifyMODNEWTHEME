// Палитра «Полночь». Меняй значения тут и пересобирай.
#pragma once

#define PN_COLOR_BLACK        0x050506  // основной фон (чёрный)
#define PN_COLOR_LIGHT_BLACK  0x1A1820  // карточки, панели (светло-чёрный)
#define PN_COLOR_RAISED       0x24212C  // приподнятые элементы
#define PN_COLOR_ACCENT       0x5E2FD0  // тёмно-фиолетовый
#define PN_COLOR_SOFT         0xC9B6FF  // нежно-фиолетовый
#define PN_COLOR_MUTED        0xA29FAB  // вторичный текст

// Во что превращается фирменный зелёный: pnSoft (нежный) или pnAccent (тёмный).
// С тёмным чёрные иконки на кнопках Play будут хуже видны.
#define PN_GREEN_TARGET pnSoft

// 1 — перекрашивать и слои CALayer/CAShapeLayer (больше покрытие), 0 — только UIKit.
// Если Spotify вылетает на старте, сначала поставь 0.
#define PN_HOOK_LAYERS 1

// 1 — через 3 секунды после запуска показать сверху плашку «Полночь загружена»
// со счётчиками перекрашенных цветов. Нужна для проверки; потом поставь 0.
#define PN_DEBUG_BANNER 1

// Мини-плеер-карточка: ровный светло-чёрный фон вместо цвета обложки, скругления.
#define PN_MINI_PLAYER_CARD   1
#define PN_MINI_PLAYER_RADIUS 20.0

// Какие части темы включены (сборка подставляет свои значения для тестовых вариантов).
#ifndef PN_ENABLE_BIRTH
#define PN_ENABLE_BIRTH 1     // цвета при создании UIColor
#endif
#ifndef PN_ENABLE_SETTERS
#define PN_ENABLE_SETTERS 1   // UIView/UILabel/UIButton
#endif
#ifndef PN_ENABLE_LAYERS
#define PN_ENABLE_LAYERS PN_HOOK_LAYERS // CALayer, градиенты, анимации
#endif
#ifndef PN_ENABLE_MINI
#define PN_ENABLE_MINI 1      // мини-плеер-карточка
#endif
