/* Pure JSON validator & native browser CompressionStream('gzip') helper for Plan 20 */

export function normalizeQuestionText(text) {
  return String(text || '')
    .trim()
    .toLowerCase()
    .replace(/[\u0640\u064B-\u065F\u0670]/g, '')
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/\s+/g, ' ');
}

export function stripUtf8Bom(rawText) {
  const s = String(rawText ?? '');
  return s.charCodeAt(0) === 0xfeff ? s.slice(1) : s;
}

const VALID_QUESTION_TYPES = new Set([
  'mcq',
  'word_wheel',
  'mini_crossword',
  'letter_tiles',
  'sequence_order',
  'match_pairs',
  'true_false_swipe',
]);

function normalizeArabicPuzzleChar(text) {
  return String(text || '')
    .replace(/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/[ىئ]/g, 'ي')
    .replace(/ؤ/g, 'و')
    .replace(/\s+/g, '');
}

function splitArabicLetters(word) {
  return Array.from(
    String(word || '').replace(/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\s]/g, ''),
  );
}

function isWordFormableFromPool(word, pool) {
  const counts = new Map();
  for (const ch of pool) {
    const k = normalizeArabicPuzzleChar(ch);
    if (!k) continue;
    counts.set(k, (counts.get(k) || 0) + 1);
  }
  for (const ch of Array.from(normalizeArabicPuzzleChar(word))) {
    const left = counts.get(ch) || 0;
    if (left <= 0) return false;
    counts.set(ch, left - 1);
  }
  return true;
}

export function validatePuzzlePayload(rawId, qType, payload, errors) {
  if (qType === 'word_wheel' || qType === 'letter_tiles') {
    const target = String(payload.targetWord ?? payload.target_word ?? '').trim();
    const poolRaw = qType === 'word_wheel'
      ? (payload.wheelLetters ?? payload.wheel_letters)
      : payload.tiles;
    const pool = Array.isArray(poolRaw) ? poolRaw.map((c) => String(c ?? '').trim()).filter(Boolean) : [];
    if (!target || pool.length < 3 || !isWordFormableFromPool(target, pool)) {
      errors.push(`اللغز ${rawId} (${qType}): الكلمة المطلوبة "${target}" لا يمكن تكوينها من الحروف المتاحة.`);
      return false;
    }
    return true;
  }

  if (qType === 'mini_crossword') {
    const rows = Number(payload.rows);
    const cols = Number(payload.cols);
    const entries = Array.isArray(payload.entries) ? payload.entries : [];
    if (!Number.isInteger(rows) || !Number.isInteger(cols) || rows < 3 || cols < 3 || rows > 7 || cols > 7) {
      errors.push(`المتقاطعة ${rawId}: أبعاد الشبكة (${rows}×${cols}) غير صالحة (المسموح 3..7).`);
      return false;
    }
    if (entries.length === 0) {
      errors.push(`المتقاطعة ${rawId}: مصفوفة الكلمات entries فارغة.`);
      return false;
    }
    const grid = Array.from({ length: rows }, () => Array(cols).fill(null));
    for (const entry of entries) {
      const word = String(entry?.word ?? '').trim();
      const chars = splitArabicLetters(word);
      const r0 = Number(entry?.row);
      const c0 = Number(entry?.col);
      const isAcross = entry?.isAcross ?? entry?.is_across ?? true;
      if (chars.length < 2 || !Number.isInteger(r0) || !Number.isInteger(c0)) {
        errors.push(`المتقاطعة ${rawId}: كلمة غير صالحة "${word}".`);
        return false;
      }
      for (let i = 0; i < chars.length; i++) {
        const r = isAcross ? r0 : r0 + i;
        const c = isAcross ? c0 + i : c0;
        if (r < 0 || r >= rows || c < 0 || c >= cols) {
          errors.push(`المتقاطعة ${rawId}: الكلمة "${word}" تخرج عن حدود الشبكة عند (${r},${c}).`);
          return false;
        }
        const existing = grid[r][c];
        if (existing !== null) {
          if (normalizeArabicPuzzleChar(existing) !== normalizeArabicPuzzleChar(chars[i])) {
            errors.push(`تعارض تقاطع في المتقاطعة ${rawId} عند الخانة (${r},${c}): الحرف "${existing}" لا يطابق "${chars[i]}" في "${word}".`);
            return false;
          }
        } else {
          grid[r][c] = chars[i];
        }
      }
    }
    return true;
  }

  if (qType === 'sequence_order') {
    const segs = Array.isArray(payload.segments) ? payload.segments.filter((s) => String(s ?? '').trim()) : [];
    if (segs.length < 3) {
      errors.push(`لغز الترتيب ${rawId}: يتطلب 3 مقاطع غير فارغة على الأقل.`);
      return false;
    }
    return true;
  }

  if (qType === 'match_pairs') {
    const pairs = Array.isArray(payload.pairs) ? payload.pairs : [];
    if (pairs.length < 3 || pairs.some((p) => !String(p?.left ?? '').trim() || !String(p?.right ?? '').trim())) {
      errors.push(`لغز التوصيل ${rawId}: يتطلب 3 أزواج صالحة غير فارغة على الأقل.`);
      return false;
    }
    return true;
  }

  if (qType === 'true_false_swipe') {
    if (!String(payload.statement ?? '').trim()) {
      errors.push(`لغز صح/خطأ ${rawId}: العبارة statement فارغة.`);
      return false;
    }
    return true;
  }
  return true;
}

export function validateAndNormalizeJson(rawData, { targetCategoryId = '' } = {}) {
  const errors = [];
  const warnings = [];
  const normalized = [];
  let meta = null;
  const fallbackCatId = String(targetCategoryId || '').trim().toLowerCase();

  const pushCandidate = (item, fallbackLevel, indexInLevel) => {
    if (!item || typeof item !== 'object') {
      errors.push(`عنصر غير صالح في المستوى ${fallbackLevel} (فهرس ${indexInLevel}).`);
      return;
    }
    const rawId = String(item.id || '').trim();
    const levelNum = Number(item.levelNumber ?? item.level_number ?? fallbackLevel);
    const qText = String(item.question ?? item.question_text ?? '').trim();
    const qType = String(item.questionType ?? item.question_type ?? 'mcq').trim().toLowerCase();
    const puzzlePayload = item.puzzlePayload ?? item.puzzle_payload ?? {};
    const minVersionCode = Number(item.minVersionCode ?? item.min_version_code ?? (qType === 'mcq' ? 1 : 29));
    const rawOptions = Array.isArray(item.options) ? item.options : [];
    const cleanOptions = rawOptions.map((o) => String(o ?? '').trim());
    const correct = Number(item.correct ?? item.correct_index ?? (qType === 'mcq' ? -1 : 0));
    const explanation = String(item.explanation ?? '').trim();
    const sortOrder = Number(item.sortOrder ?? item.sort_order ?? 100 + indexInLevel);

    if (!/^[a-zA-Z0-9_-]{3,80}$/.test(rawId)) {
      errors.push(`معرّف السؤال غير صالح "${rawId}" (يجب 3–80 حرفاً إنجليزياً/أرقاماً/شرطة).`);
      return;
    }
    if (!Number.isInteger(levelNum) || levelNum < 1 || levelNum > 100) {
      errors.push(`رقم المستوى غير صالح (${levelNum}) للسؤال ${rawId} (المسموح 1..100).`);
      return;
    }
    if (qText.length < 3) {
      errors.push(`نص السؤال قصير جداً للمعرّف ${rawId}.`);
      return;
    }
    if (!VALID_QUESTION_TYPES.has(qType)) {
      errors.push(`نوع السؤال "${qType}" غير مدعوم للمعرّف ${rawId}.`);
      return;
    }
    if (qType === 'mcq') {
      if (cleanOptions.length !== 4 || cleanOptions.some((o) => o.length === 0)) {
        errors.push(`السؤال ${rawId} يجب أن يحتوي على 4 خيارات غير فارغة تماماً.`);
        return;
      }
    } else {
      if (!puzzlePayload || typeof puzzlePayload !== 'object' || Array.isArray(puzzlePayload)) {
        errors.push(`السؤال التفاعلي ${rawId} (${qType}) يتطلب كائن puzzlePayload صالح.`);
        return;
      }
      const effectiveCat = (meta?.categoryId || fallbackCatId).toLowerCase();
      const isOasisCat = effectiveCat === 'puzzle_oasis';
      if (!isOasisCat) {
        if (cleanOptions.length !== 4 || cleanOptions.some((o) => o.length === 0)) {
          errors.push(`السؤال التفاعلي ${rawId} يجب أن يحتوي على 4 خيارات MCQ احتياطية غير فارغة (لحماية النسخ القديمة).`);
          return;
        }
      } else if (![0, 2, 4].includes(cleanOptions.length)) {
        errors.push(`السؤال التفاعلي ${rawId} في واحة الألغاز يجب أن يحمل 0 أو 2 أو 4 خيارات احتياطية.`);
        return;
      }
      if (!validatePuzzlePayload(rawId, qType, puzzlePayload, errors)) {
        return;
      }
    }
    const maxCorrectIdx = cleanOptions.length > 0 ? cleanOptions.length - 1 : 0;
    if (!Number.isInteger(correct) || correct < 0 || correct > maxCorrectIdx) {
      errors.push(`فهرس الإجابة الصحيحة (${correct}) غير صالح للسؤال ${rawId} (المسموح 0..${maxCorrectIdx}).`);
      return;
    }
    if (!explanation) {
      warnings.push(`السؤال ${rawId} بدون شرح تاريخي/شرعي (explanation).`);
    }

    const rawSyncScope = item.syncScope ?? item.sync_scope;
    const rawIsVisible = item.isVisible !== undefined ? item.isVisible : item.is_visible;

    normalized.push({
      id: rawId,
      level_number: levelNum,
      question_text: qText,
      options: cleanOptions,
      correct_index: correct,
      explanation,
      question_type: qType,
      puzzle_payload: puzzlePayload && typeof puzzlePayload === 'object' ? puzzlePayload : {},
      min_version_code: Number.isFinite(minVersionCode) ? Math.max(1, Math.trunc(minVersionCode)) : 1,
      sync_scope: qType !== 'mcq' ? 'solo_only' : (rawSyncScope === 'all_with_fallback' ? 'all_with_fallback' : 'solo_only'),
      sort_order: Number.isFinite(sortOrder) ? Math.trunc(sortOrder) : 100,
      is_visible: rawIsVisible !== false,
    });
  };

  if (Array.isArray(rawData)) {
    rawData.forEach((item, idx) => pushCandidate(item, Number(item?.levelNumber ?? item?.level_number ?? 1), idx));
  } else if (rawData && typeof rawData === 'object' && rawData.levels && typeof rawData.levels === 'object') {
    const rawDrawMode = rawData.levelDrawMode ?? rawData.level_draw_mode;
    meta = {
      categoryId: String(rawData.categoryId || rawData.category_id || '').trim().toLowerCase(),
      categoryName: String(rawData.categoryName || rawData.category_name || '').trim(),
      description: String(rawData.description || '').trim(),
      colorHex: String(rawData.colorHex || rawData.color_hex || '#1B5E20').trim(),
      iconName: String(rawData.iconName || rawData.icon_name || rawData.iconKey || 'quiz_rounded').trim(),
      totalLevels: Number(rawData.totalLevels || rawData.total_levels || 0) || null,
      questionsPerLevel: Number(rawData.questionsPerLevel || rawData.questions_per_level || 10) || 10,
      levelDrawMode: rawDrawMode === 'rotating_pool' ? 'rotating_pool' : 'fixed',
    };
    const levelKeys = Object.keys(rawData.levels).sort((a, b) => Number(a) - Number(b));
    for (const lk of levelKeys) {
      const lvlNum = Number(lk);
      const list = rawData.levels[lk];
      if (!Array.isArray(list)) {
        errors.push(`المستوى "${lk}" يجب أن يكون مصفوفة أسئلة.`);
        continue;
      }
      list.forEach((item, idx) => pushCandidate(item, lvlNum, idx));
    }
  } else if (rawData && typeof rawData === 'object' && Array.isArray(rawData.stages)) {
    meta = {
      categoryId: String(rawData.categoryId || rawData.category_id || 'puzzle_oasis').trim().toLowerCase(),
      categoryName: String(rawData.packTitle || rawData.categoryName || 'واحة الألغاز والمعرفة').trim(),
      description: String(rawData.description || '').trim(),
      colorHex: String(rawData.colorHex || '#D97706').trim(),
      iconName: 'auto_awesome_rounded',
      totalLevels: rawData.stages.length || null,
      questionsPerLevel: 4,
      levelDrawMode: 'fixed',
    };
    rawData.stages.forEach((stage, sIdx) => {
      const lvlNum = Number(stage?.index ?? sIdx + 1);
      const qs = Array.isArray(stage?.questions) ? stage.questions : [];
      qs.forEach((item, qIdx) => pushCandidate(item, lvlNum, qIdx));
    });
  } else {
    errors.push('صيغة JSON غير مدعومة: يجب أن يحتوي الملف على كائن به حقل "levels" أو "stages" أو مصفوفة أسئلة.');
  }

  const seenIds = new Set();
  const seenTexts = new Map();
  for (const q of normalized) {
    if (seenIds.has(q.id)) {
      errors.push(`تكرار معرّف السؤال "${q.id}" داخل الملف.`);
    } else {
      seenIds.add(q.id);
    }
    const normText = normalizeQuestionText(q.question_text);
    if (seenTexts.has(normText)) {
      warnings.push(`نص سؤال مكرر بين (${seenTexts.get(normText)}) و(${q.id}).`);
    } else {
      seenTexts.set(normText, q.id);
    }
  }

  if (normalized.length === 0 && errors.length === 0) {
    errors.push('الملف لا يحتوي على أي أسئلة صالحة للاستيراد.');
  }

  return { normalized, meta, errors, warnings };
}

export async function compressJsonToGzipBytes(obj) {
  const jsonText = JSON.stringify(obj);
  const rawBytes = new TextEncoder().encode(jsonText);
  if (typeof CompressionStream === 'undefined') {
    throw new Error('المتصفح الحالي لا يدعم CompressionStream("gzip"). استخدم Edge أو Chrome حديثاً.');
  }
  const stream = new Blob([rawBytes]).stream().pipeThrough(new CompressionStream('gzip'));
  const compressedBuffer = await new Response(stream).arrayBuffer();
  return { rawBytes, gzBytes: new Uint8Array(compressedBuffer) };
}
