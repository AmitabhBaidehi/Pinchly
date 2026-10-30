# Pinchly Design System: Golden Hour

Pinchly is an AI-powered note organizing application designed around the **Golden Hour** aesthetic. The design is warm, radiant, and refined, celebrating culinary and travel discoveries with high-contrast typography and magazine-quality card layouts.

---

## 1. Color System (60-30-10 Rule)

Pinchly strictly adheres to the 60-30-10 color allocation rule to preserve harmony and prevent visual clutter:
- **60% Dominant (Canvas & Cards)**: Warm cream background (`#FFF8F3` Light / `#170F1F` Dark) and clean surface cards (`#FFFFFF` Light / `#221730` Dark).
- **30% Secondary (Structure & Typography)**: Deep aubergine (`#4A2A5E` Light / `#D5B6F0` Dark) for AppBars, headings, labels, and primary buttons.
- **10% Accents (High-Intent Highlights)**:
  - **Coral** (`#FF6B4A` Light / `#FF8A70` Dark): Reserved strictly for the single primary Call-to-Action (CTA) per screen.
  - **Apricot** (`#FFB26B` Light / `#FFC58F` Dark): Used for filter chips, highlights, sparkles, and secondary badges.

> **CRITICAL CONTRAST RULE**: Text on **Coral** and **Apricot** is **ALWAYS deep aubergine (`#231530`)**, never white. This guarantees WCAG 2.1 compliance (>= 4.5:1 ratio).

### Palette Reference

| Token | Light Value | Dark Value | Purpose |
| :--- | :--- | :--- | :--- |
| `background` | `#FFF8F3` (Cream) | `#170F1F` (Deep Plum) | Full screen scaffold background |
| `surface` | `#FFFFFF` (White) | `#221730` (Plum Surface) | Cards, sheets, dialog surfaces |
| `primary` | `#4A2A5E` (Aubergine) | `#D5B6F0` (Lavender) | Brand color, AppBars, headings |
| `onPrimary` | `#FFFFFF` | `#231530` | Text/icons on primary containers |
| `secondary` (Coral) | `#FF6B4A` | `#FF8A70` | Primary action CTA (Analyze/Save) |
| `onSecondary` | `#231530` (Aubergine) | `#231530` (Aubergine) | Contrast-compliant text on coral |
| `tertiary` (Apricot) | `#FFB26B` | `#FFC58F` | Highlights, filter chips |
| `onTertiary` | `#231530` (Aubergine) | `#231530` (Aubergine) | Contrast-compliant text on apricot |
| `textPrimary` | `#231530` | `#F3EAF7` | Primary body and headings |
| `textSecondary` | `#6B5A78` | `#B8A9C4` | Captions, metadata, hints |
| `outline` | `#E6DCE8` | `#3A2C48` | Card borders, dividers |
| `success` | `#2E9E5B` | `#5BD18B` | Success badges and confirmations |
| `error` | `#D92D20` | `#FF8B80` | Error messages and destructive actions |

---

## 2. Category Color Identity

Categories are paired with unique semantic accents and iconography:
- **Recipes**: Coral (`#FF6B4A` Light / `#FF8A70` Dark) with `Icons.restaurant_menu`.
- **Trips / Travel**: Dusk Purple (`#7A5C99` Light / `#B79ADB` Dark) with `Icons.place`.
- **Tech / Productivity / Tools**: Apricot (`#FFB26B` Light / `#FFC58F` Dark) with `Icons.bolt`.
- **Others / General**: Deep Aubergine Tonal (`#4A2A5E` Light / `#D5B6F0` Dark) with `Icons.article`.

---

## 3. Typography Hierarchy

Pinchly uses Google Fonts with offline system font fallbacks:
- **Headings & Display**: `Plus Jakarta Sans` (700 bold, 600 semi-bold).
- **Body & Captions**: `Inter` (400 regular, 500 medium, 600 semi-bold).

---

## 4. Shapes & Elevations

- **Cards**: Border radius `20dp`, subtle `0.8dp` border (`outline`), elevation `0-1dp`.
- **Buttons**: Pill/Stadium shape (`StadiumBorder()`), minimum touch target `48x48dp`.
- **Chips**: Fully rounded (`StadiumBorder()`).
- **Inputs**: Rounded rectangle `14dp`.
- **Transitions**: 150-250ms ease-out transitions for smooth user feedback.
