# Changelog

## 1.0.0 (2026-12-16)

- First release.
- 9 font styles: Noto Sans (regular, bold, italic, bold italic), Noto Serif (regular, bold), Montserrat (regular, bold), JetBrains Mono.
- Full Kazakh Cyrillic (42 letters), Kazakh Latin 2021, Tote through a Noto Sans Arabic fallback, «», №, ₸.
- Ready theme `kazakh_theme.tres` with label styles KzTitle, KzSubtitle, KzHeader, KzBody, KzCaption, KzSerif, KzSerifBold, KzMono.
- `KazakhFonts` autoload: get_font, apply_to, use_in_window, missing_chars, supports_kazakh, kz_upper, kz_lower, kz_latin_upper, kz_latin_lower.
- Editor menu: Project > Tools > Kazakh Fonts: Use as project theme.
- Demo scene with 6 pages and a self-test page.
- 151 automated tests; tested on Godot 4.2.2, 4.3, 4.5.1 and 4.7.
