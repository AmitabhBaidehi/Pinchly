# UI Theme: "Calm Indigo" (Material 3)
Light: primary #3F4BB8, onPrimary #FFFFFF, primaryContainer #E0E3FF, secondary(teal accent) #00897B, secondaryContainer #CDEDE8, background #F8F9FC, surface #FFFFFF, surfaceVariant #EEF0F6, outline #C5C9D6, text primary #1B1E2B, text secondary #5B6074, error #BA1A1A, success #2E7D32, warning #ED8A00.
Dark: primary #B9C0FF, onPrimary #1A237E, primaryContainer #2D3799, secondary #6FD6C8, background #11131C, surface #1A1D29, surfaceVariant #262A38, outline #444A5E, text primary #E4E6F2, text secondary #A3A8BD, error #FFB4AB.
Typography: Inter (via google_fonts). Display 28/700, Headline 22/600, Title 18/600, Body 16/400 (line-height 1.5), Label 13/500. Respect system font scaling.
Shape: cards radius 16, buttons radius 12, chips radius 20, input radius 12. Spacing scale 4/8/12/16/24/32; screen padding 16. Elevation: mostly 0-1, use outlines/tonal surfaces.
Components: primary FilledButton, secondary OutlinedButton, rounded search/URL field with paste icon, category chips with icon + label, note card (title, 2-line summary, category chip, source badge, date), status banner (icon + text, never color-only), empty-state with simple icon + guidance.
Category icons: Recipe=restaurant, Directory=apps, Tutorial=code, Educational=school, Comparison=compare_arrows, Travel=place, Productivity=bolt, Business=work, General=notes.
Rules: no heavy gradients, minimal animation (150-250ms), min touch target 48dp, contrast WCAG AA, every icon button has a semantic label. All colors/text styles ONLY from the theme, never hardcoded in widgets.
