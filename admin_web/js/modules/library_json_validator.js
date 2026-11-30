/* Pure JSON parser, validator & hierarchical template builder for Dynamic Library Bulk CMS (026) */

const BUILTIN_SECTION_DEFAULTS = Object.freeze({
  stories: { title: 'قصص وعبر', icon_name: 'auto_stories_rounded', color_hex: '#D4AF37', sort_order: 10 },
  azkar: { title: 'الأذكار', icon_name: 'nights_stay_rounded', color_hex: '#38BDF8', sort_order: 20 },
  duas: { title: 'أدعية مستجابة', icon_name: 'volunteer_activism_rounded', color_hex: '#10B981', sort_order: 30 },
  hadith: { title: 'الحديث الشريف', icon_name: 'format_quote_rounded', color_hex: '#F59E0B', sort_order: 40 },
  wisdom: { title: 'حكم وأقوال', icon_name: 'lightbulb_rounded', color_hex: '#A78BFA', sort_order: 50 },
  jokes: { title: 'طرائف عربية', icon_name: 'emoji_emotions_rounded', color_hex: '#FB7185', sort_order: 60 },
  quran: { title: 'القرآن الكريم', icon_name: 'menu_book_rounded', color_hex: '#22C55E', sort_order: 70 },
});

export const LIBRARY_ICON_OPTIONS = Object.freeze([
  ['auto_stories_rounded', 'كتاب مفتوح (قصص)'],
  ['nights_stay_rounded', 'هلال (أذكار)'],
  ['volunteer_activism_rounded', 'دعاء وعطاء'],
  ['format_quote_rounded', 'اقتباس (أحاديث)'],
  ['lightbulb_rounded', 'مصباح (حكم وأقوال)'],
  ['emoji_emotions_rounded', 'ابتسامة (طرائف)'],
  ['menu_book_rounded', 'مصحف / كتاب'],
  ['mosque_rounded', 'مسجد'],
  ['history_edu_rounded', 'تاريخ وسيرة'],
  ['balance_rounded', 'ميزان (فقه وأخلاق)'],
  ['account_balance_rounded', 'تراث وحضارة'],
  ['auto_awesome_rounded', 'نجم متلألئ'],
  ['shield_rounded', 'درع الصحابة'],
  ['castle_rounded', 'قلعة الفتوحات'],
  ['emoji_events_rounded', 'كأس الإنجاز'],
]);

export function stripUtf8Bom(rawText) {
  const s = String(rawText ?? '');
  return s.charCodeAt(0) === 0xfeff ? s.slice(1) : s;
}

function normalizeArabic(text) {
  return String(text || '')
    .trim()
    .toLowerCase()
    .replace(/[\u0640\u064B-\u065F\u0670]/g, '')
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/\s+/g, ' ');
}

function extractSubSectionsArray(obj) {
  if (!obj || typeof obj !== 'object' || Array.isArray(obj)) return null;
  const candidate = obj.sub_sections ?? obj.subSections ?? obj.groups ?? obj.categories;
  return Array.isArray(candidate) ? candidate : null;
}

function normalizeItem(raw, idx, sectionLabel, errors, warnings, forcedSubtitle = '', baseSortOrder = 100) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    errors.push(`عنصر غير صالح في (${sectionLabel}) عند الفهرس ${idx + 1}.`);
    return null;
  }

  const id = String(raw.id ?? '').trim();
  const title = String(raw.title ?? '').trim();
  const content = String(raw.content ?? '').trim();
  const subtitle = forcedSubtitle || String(raw.subtitle ?? raw.category ?? raw.type ?? '').trim();
  const sourceRef = String(raw.source_ref ?? raw.sourceRef ?? raw.author ?? '').trim();
  const rawSort = raw.sort_order ?? raw.sortOrder;
  const hasExplicitSort = Number.isFinite(Number(rawSort)) && String(rawSort ?? '').trim() !== '';
  const sortOrder = forcedSubtitle
    ? baseSortOrder + (hasExplicitSort ? Math.trunc(Number(rawSort)) : idx + 1)
    : (hasExplicitSort ? Math.trunc(Number(rawSort)) : baseSortOrder + idx + 1);
  const rawVis = raw.is_visible !== undefined ? raw.is_visible : raw.isVisible;
  const isVisible = rawVis !== false;

  if (id && !/^[a-zA-Z0-9_-]{2,80}$/.test(id)) {
    errors.push(`معرّف غير صالح "${id}" في (${sectionLabel}) — المسموح 2 إلى 80 حرفاً إنجليزياً/أرقاماً/شرطة.`);
    return null;
  }
  if (title.length < 2) {
    errors.push(`عنوان قصير جداً (أقل من حرفين) في (${sectionLabel}) عند العنصر #${idx + 1}.`);
    return null;
  }
  if (content.length < 3) {
    errors.push(`محتوى قصير جداً للعنصر "${title}" في (${sectionLabel}).`);
    return null;
  }
  if (!subtitle && !sourceRef) {
    warnings.push(`العنصر "${title}" بدون تصنيف فرعي أو مصدر موثق (اختياري).`);
  }

  const out = { title, subtitle, content, source_ref: sourceRef, sort_order: sortOrder, is_visible: isVisible };
  if (id) out.id = id;
  return out;
}

function normalizeSectionMeta(raw, fallbackId = '') {
  if (!raw || typeof raw !== 'object') return null;
  const id = String(raw.id ?? raw.section_id ?? raw.sectionId ?? fallbackId).trim().toLowerCase();
  const def = BUILTIN_SECTION_DEFAULTS[id];
  const title = String(raw.title ?? raw.name ?? def?.title ?? '').trim();
  const iconName = String(raw.icon_name ?? raw.iconName ?? def?.icon_name ?? 'auto_stories_rounded').trim();
  const colorHex = String(raw.color_hex ?? raw.colorHex ?? def?.color_hex ?? '#D4AF37').trim().toUpperCase();
  const rawSort = raw.sort_order ?? raw.sortOrder ?? def?.sort_order;
  const sortOrder = Number.isFinite(Number(rawSort)) ? Math.trunc(Number(rawSort)) : 100;
  const isVisible = (raw.is_visible ?? raw.isVisible) !== false;
  return { id, title, icon_name: iconName, color_hex: colorHex, sort_order: sortOrder, is_visible: isVisible };
}

/**
 * Parses and validates 4 supported JSON formats:
 * 1) Hierarchical Section: `{ section: {...}, sub_sections: [ { title, sort_order, items: [...] } ] }`
 * 2) Flat Section Object: `{ section: {...}, items: [...] }`
 * 3) Array of Items: `[ { title, content, subtitle|category, source_ref|author, id? } ]`
 * 4) Multi-Section Object: `{ stories: [...], azkar: { sub_sections: [...] } }` or `{ sections, content }`
 */
export function validateLibraryJson(rawData) {
  const errors = [];
  const warnings = [];
  const groups = [];
  let detectedFormat = 'single_array';

  const registerItemsList = (sectionId, sectionMeta, rawItems, subSectionSummary = []) => {
    const label = sectionId || 'القسم المحدد';
    if (!Array.isArray(rawItems)) {
      errors.push(`قائمة العناصر في (${label}) يجب أن تكون مصفوفة JSON.`);
      return;
    }
    const items = [];
    const seenIds = new Set();
    const seenTitles = new Map();

    rawItems.forEach((entry, idx) => {
      const clean = entry.__normalized
        ? entry.item
        : normalizeItem(entry, idx, label, errors, warnings);
      if (!clean) return;
      if (clean.id) {
        if (seenIds.has(clean.id)) {
          errors.push(`تكرار المعرّف "${clean.id}" داخل القسم (${label}).`);
          return;
        }
        seenIds.add(clean.id);
      }
      const titleKey = `${normalizeArabic(clean.subtitle)}::${normalizeArabic(clean.title)}`;
      if (seenTitles.has(titleKey)) {
        warnings.push(`عنوان مكرر محتمل "${clean.title}" في (${label}).`);
      } else {
        seenTitles.set(titleKey, clean.id || `#${idx + 1}`);
      }
      items.push(clean);
    });

    if (items.length > 0) {
      groups.push({ sectionId: sectionId || '', sectionMeta, items, subSections: subSectionSummary });
    }
  };

  const registerHierarchicalSubSections = (sectionId, sectionMeta, subSectionsArr) => {
    const label = sectionId || 'القسم المحدد';
    const flattened = [];
    const subSummary = [];

    subSectionsArr.forEach((sub, subIdx) => {
      if (!sub || typeof sub !== 'object' || Array.isArray(sub)) {
        errors.push(`قسم فرعي غير صالح في (${label}) عند الفهرس ${subIdx + 1}.`);
        return;
      }
      const subTitle = String(sub.title ?? sub.name ?? '').trim();
      if (subTitle.length < 2) {
        errors.push(`اسم القسم الفرعي قصير جداً في (${label}) عند الفهرس ${subIdx + 1}.`);
        return;
      }
      const rawOrder = sub.sort_order ?? sub.sortOrder;
      const subOrder = Number.isFinite(Number(rawOrder)) && Number(rawOrder) >= 1
        ? Math.trunc(Number(rawOrder))
        : subIdx + 1;
      const rawItems = sub.items;
      if (!Array.isArray(rawItems)) {
        errors.push(`القسم الفرعي "${subTitle}" يجب أن يحتوي على مصفوفة "items".`);
        return;
      }
      let validCount = 0;
      rawItems.forEach((rawItem, itemIdx) => {
        const clean = normalizeItem(rawItem, itemIdx, `${label} / ${subTitle}`, errors, warnings, subTitle, subOrder * 1000);
        if (clean) {
          flattened.push({ __normalized: true, item: clean });
          validCount += 1;
        }
      });
      subSummary.push({ title: subTitle, count: validCount, sortOrder: subOrder });
    });

    registerItemsList(sectionId, sectionMeta, flattened, subSummary);
  };

  if (Array.isArray(rawData)) {
    detectedFormat = 'single_array';
    registerItemsList('', null, rawData);
  } else if (rawData && typeof rawData === 'object') {
    const topSubs = extractSubSectionsArray(rawData);
    if (topSubs) {
      detectedFormat = 'hierarchical_section';
      const meta = normalizeSectionMeta(rawData.section || rawData);
      if (meta?.id && !/^[a-z0-9_]{2,48}$/.test(meta.id)) {
        errors.push(`معرّف القسم غير صالح "${meta.id}".`);
      } else {
        registerHierarchicalSubSections(meta?.id || '', meta, topSubs);
      }
    } else if (Array.isArray(rawData.items)) {
      detectedFormat = 'single_object';
      const meta = normalizeSectionMeta(rawData.section || rawData);
      if (meta?.id && !/^[a-z0-9_]{2,48}$/.test(meta.id)) {
        errors.push(`معرّف القسم غير صالح "${meta.id}".`);
      } else {
        registerItemsList(meta?.id || '', meta, rawData.items);
      }
    } else {
      const contentObj = rawData.content && typeof rawData.content === 'object' && !Array.isArray(rawData.content)
        ? rawData.content
        : rawData;
      const sectionsById = new Map();
      if (Array.isArray(rawData.sections)) {
        rawData.sections.forEach((s) => {
          const m = normalizeSectionMeta(s);
          if (m?.id) sectionsById.set(m.id, m);
        });
      }
      const keys = Object.keys(contentObj).filter(
        (k) => k !== 'meta' && k !== 'sections' && (Array.isArray(contentObj[k]) || extractSubSectionsArray(contentObj[k])),
      );
      if (keys.length === 0) {
        errors.push('صيغة JSON غير مدعومة: أدخل { section, sub_sections } أو { section, items } أو مصفوفة عناصر [...] أو ملف أقسام متعددة.');
      } else {
        detectedFormat = keys.length > 1 || sectionsById.size > 0 ? 'multi_section' : 'single_object';
        for (const secKey of keys) {
          const cleanSecId = secKey.trim().toLowerCase();
          if (!/^[a-z0-9_]{2,48}$/.test(cleanSecId)) {
            errors.push(`معرّف القسم غير صالح "${secKey}".`);
            continue;
          }
          const meta = sectionsById.get(cleanSecId) ||
            (BUILTIN_SECTION_DEFAULTS[cleanSecId] ? normalizeSectionMeta({ id: cleanSecId }) : null);
          const nestedSubs = extractSubSectionsArray(contentObj[secKey]);
          if (nestedSubs) {
            registerHierarchicalSubSections(cleanSecId, meta, nestedSubs);
          } else {
            registerItemsList(cleanSecId, meta, contentObj[secKey]);
          }
        }
      }
    }
  } else {
    errors.push('ملف JSON يجب أن يكون مصفوفة أو كائناً صالحاً.');
  }

  const totalItems = groups.reduce((acc, g) => acc + g.items.length, 0);
  if (totalItems === 0 && errors.length === 0) {
    errors.push('لم يتم العثور على أي عناصر مكتبة صالحة للاستيراد.');
  }

  return { detectedFormat, groups, totalItems, errors, warnings };
}

export function buildSampleLibraryJsonTemplate() {
  return {
    section: {
      id: 'azkar',
      title: 'الأذكار',
      icon_name: 'nights_stay_rounded',
      color_hex: '#38BDF8',
      sort_order: 20,
      is_visible: true,
    },
    sub_sections: [
      {
        title: 'أذكار الصباح',
        sort_order: 1,
        items: [
          {
            id: 'az_morning_01',
            title: 'سيد الاستغفار',
            content: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ.',
            source_ref: 'صحيح البخاري (6306)',
          },
        ],
      },
      {
        title: 'أذكار المساء',
        sort_order: 2,
        items: [
          {
            id: 'az_evening_01',
            title: 'أمسينا وأمسى الملك لله',
            content: 'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
            source_ref: 'صحيح مسلم (2723)',
          },
        ],
      },
    ],
  };
}
