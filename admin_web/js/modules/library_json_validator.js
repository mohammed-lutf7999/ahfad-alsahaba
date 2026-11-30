/* Pure JSON parser, validator & template builder for Dynamic Library Bulk CMS (026) */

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

function normalizeItem(raw, idx, sectionLabel, errors, warnings) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    errors.push(`عنصر غير صالح في (${sectionLabel}) عند الفهرس ${idx + 1}.`);
    return null;
  }

  const id = String(raw.id ?? '').trim();
  const title = String(raw.title ?? '').trim();
  const content = String(raw.content ?? '').trim();
  const subtitle = String(raw.subtitle ?? raw.category ?? raw.type ?? '').trim();
  const sourceRef = String(raw.source_ref ?? raw.sourceRef ?? raw.author ?? '').trim();
  const rawSort = raw.sort_order ?? raw.sortOrder;
  const sortOrder = Number.isFinite(Number(rawSort)) && String(rawSort ?? '').trim() !== ''
    ? Math.trunc(Number(rawSort))
    : 100 + idx + 1;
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

  const out = {
    title,
    subtitle,
    content,
    source_ref: sourceRef,
    sort_order: sortOrder,
    is_visible: isVisible,
  };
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
 * Parses and validates 3 supported JSON formats:
 * 1) Array of items: `[ { title, content, subtitle|category, source_ref|author, id? } ]`
 * 2) Single section object: `{ section: { id, title, ... }, items: [...] }`
 * 3) Multi-section object: `{ stories: [...], azkar: [...] }` or `{ sections: [...], content: { ... } }`
 */
export function validateLibraryJson(rawData) {
  const errors = [];
  const warnings = [];
  const groups = [];
  let detectedFormat = 'single_array';

  const registerGroup = (sectionId, sectionMeta, rawItems) => {
    const label = sectionId || 'القسم المحدد';
    if (!Array.isArray(rawItems)) {
      errors.push(`قائمة العناصر في (${label}) يجب أن تكون مصفوفة JSON.`);
      return;
    }
    const items = [];
    const seenIds = new Set();
    const seenTitles = new Map();

    rawItems.forEach((rawItem, idx) => {
      const clean = normalizeItem(rawItem, idx, label, errors, warnings);
      if (!clean) return;
      if (clean.id) {
        if (seenIds.has(clean.id)) {
          errors.push(`تكرار المعرّف "${clean.id}" داخل القسم (${label}).`);
          return;
        }
        seenIds.add(clean.id);
      }
      const normKey = normalizeArabic(clean.title);
      if (seenTitles.has(normKey)) {
        warnings.push(`عنوان مكرر محتمل "${clean.title}" في (${label}).`);
      } else {
        seenTitles.set(normKey, clean.id || `#${idx + 1}`);
      }
      items.push(clean);
    });

    if (items.length > 0) {
      groups.push({ sectionId: sectionId || '', sectionMeta, items });
    }
  };

  if (Array.isArray(rawData)) {
    detectedFormat = 'single_array';
    registerGroup('', null, rawData);
  } else if (rawData && typeof rawData === 'object') {
    if (Array.isArray(rawData.items)) {
      detectedFormat = 'single_object';
      const meta = normalizeSectionMeta(rawData.section || rawData);
      if (meta?.id && !/^[a-z0-9_]{2,48}$/.test(meta.id)) {
        errors.push(`معرّف القسم غير صالح "${meta.id}".`);
      } else {
        registerGroup(meta?.id || '', meta, rawData.items);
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
      const keys = Object.keys(contentObj).filter((k) => k !== 'meta' && k !== 'sections' && Array.isArray(contentObj[k]));
      if (keys.length === 0) {
        errors.push('صيغة JSON غير مدعومة: أدخل مصفوفة عناصر [...] أو كائن { section, items } أو كائن أقسام { stories: [...], azkar: [...] }.');
      } else {
        detectedFormat = keys.length > 1 || sectionsById.size > 0 ? 'multi_section' : 'single_object';
        for (const secKey of keys) {
          const cleanSecId = secKey.trim().toLowerCase();
          if (!/^[a-z0-9_]{2,48}$/.test(cleanSecId)) {
            errors.push(`معرّف القسم غير صالح "${secKey}" (أحرف إنجليزية صغيرة وأرقام وشرطة سفلية فقط).`);
            continue;
          }
          const meta = sectionsById.get(cleanSecId) ||
            (BUILTIN_SECTION_DEFAULTS[cleanSecId] ? normalizeSectionMeta({ id: cleanSecId }) : null);
          registerGroup(cleanSecId, meta, contentObj[secKey]);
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
    items: [
      {
        id: 'azkar_morning_01',
        title: 'سيد الاستغفار',
        subtitle: 'أذكار الصباح والمساء',
        content: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ.',
        source_ref: 'صحيح البخاري (6306)',
        sort_order: 1,
        is_visible: true,
      },
      {
        title: 'آية الكرسي بعد الصلوات',
        subtitle: 'أذكار بعد الصلاة',
        content: 'مَن قرأَ آيةَ الكرسيِّ دبرَ كلِّ صلاةٍ مكتوبةٍ لم يمنعهُ مِن دخولِ الجنَّةِ إلَّا أن يموتَ.',
        source_ref: 'النسائي في السنن الكبرى',
        sort_order: 2,
      },
    ],
  };
}
