---
name: cms-content-json-generator
description: >-
  Generates and auto-validates authentic UTF-8 hierarchical JSON content packs for
  Ahfad Al-Sahaba admin_web CMS — supporting 3-level Library packs (Section ->
  sub_sections -> items for azkar, stories, duas, hadith, wisdom, jokes, quran, or
  custom sections) and Quiz question packs (023/024). Activate whenever the user asks
  to create, expand, or update Library or Quiz JSON content files.
---

# Ahfad Al-Sahaba CMS Content JSON Generator

Generate verified, authentic Islamic & historical UTF-8 JSON packs ready for direct upload in `admin_web/` with **zero validation errors**.

## 1. Hierarchical Library JSON Pack (PRIMARY Default Format — `Migration 026`)

ALWAYS structure Library content hierarchically using `sub_sections` so players see clean browsable sub-categories inside every main section (e.g., inside `azkar`: أذكار الصباح، أذكار المساء، أذكار من القرآن، أذكار من السنة، فضل الأذكار; inside `stories`: قصص الأنبياء، قصص الصحابة، قصص التابعين; inside `duas`: أدعية قرآنية، أدعية نبوية، أدعية الكرب):

```json
{
  "section": {
    "id": "azkar",
    "title": "الأذكار",
    "icon_name": "nights_stay_rounded",
    "color_hex": "#38BDF8",
    "sort_order": 20,
    "is_visible": true
  },
  "sub_sections": [
    {
      "title": "أذكار الصباح",
      "sort_order": 1,
      "items": [
        {
          "id": "az_morning_01",
          "title": "آية الكرسي",
          "content": "النص الكامل مشكولاً مع التكرار والفضل عبر \\n",
          "source_ref": "سورة البقرة (255)",
          "is_visible": true
        }
      ]
    },
    {
      "title": "أذكار المساء",
      "sort_order": 2,
      "items": []
    }
  ]
}
```

### Strict Constraints (`026_library_bulk_cms.sql` & `library_json_validator.js`)
- **Built-in Section IDs:** `stories` (قصص وعبر), `azkar` (الأذكار), `duas` (أدعية مستجابة), `hadith` (الحديث الشريف), `wisdom` (حكم وأقوال), `jokes` (طرائف عربية), `quran` (القرآن الكريم).
- **Section ID Regex:** `^[a-z0-9_]{2,48}$` (lowercase ASCII, digits, underscore).
- **Item ID Regex:** `^[a-zA-Z0-9_-]{2,80}$` (unique across the entire file, no spaces).
- **Sub-Section Ordering:** `sub_sections[].sort_order` is `1..99`; the uploader maps each item to `subtitle = sub_section.title` and `sort_order = (sub_order * 1000) + item_index`, preserving exact sub-section and item order with zero SQL changes.
- **Color Hex:** `^#[0-9A-F]{6}$`.
- **Approved `icon_name` Values ONLY (`CmsIconRegistry`):**
  `auto_stories_rounded`, `nights_stay_rounded`, `volunteer_activism_rounded`,
  `format_quote_rounded`, `lightbulb_rounded`, `emoji_emotions_rounded`,
  `menu_book_rounded`, `mosque_rounded`, `history_edu_rounded`, `balance_rounded`,
  `account_balance_rounded`, `auto_awesome_rounded`, `shield_rounded`,
  `castle_rounded`, `emoji_events_rounded`.
- **Limits:** `title >= 2` chars, `content >= 3` chars, max `500` total items per file, zero duplicate IDs.

## 2. Quiz Question JSON Packs (`Migration 023/024`)
- Format: `{ "categoryId", "categoryName", "description", "colorHex", "iconName", "totalLevels", "questionsPerLevel", "levelDrawMode": "fixed"|"rotating_pool", "levels": { "1": [ ... ] } }`.
- Question fields: `id` (`^[a-zA-Z0-9_-]{3,80}$`), `question` (`>=3`), `options` (`4` non-empty strings), `correct` (`0..3`), `explanation` (non-empty).

## 3. Scholarship & Content Quality Standards
- Rely strictly on authentic Islamic & historical sources (البخاري، مسلم، السنن الصحيحة، السيرة النبوية لابن هشام، البداية والنهاية، سير أعلام النبلاء، الرحيق المختوم).
- Never include fabricated hadiths (الموضوعات) or unverified stories presented as authentic.
- Use accurate diacritics for Qur'an, Adhkar, and Hadith, with clean `\n` paragraphing and explicit repetition counts/virtues where authentic.

## 4. Output Location & Mandatory Pre-Delivery Validation
1. Save uploadable JSON files under `assets_raw/library_json/<name>.json` (or `assets_raw/quiz_json/<name>.json`) — NEVER inside `assets/` bundled into `pubspec.yaml`.
2. **MANDATORY:** Validate every generated file with Node against `admin_web/js/modules/library_json_validator.js` (or `bulk_json_validator.js`) and verify `errors.length === 0` before presenting it.
3. Delete temporary local JSON files cleanly once the user confirms upload.
