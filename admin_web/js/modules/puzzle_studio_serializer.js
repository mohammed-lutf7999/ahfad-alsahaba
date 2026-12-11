import { validatePuzzlePayload } from './bulk_json_validator.js';

const ARABIC_DISTRACTORS = ['م', 'ن', 'ر', 'س', 'ع', 'ف', 'ق', 'ل', 'د', 'ب', 'ت', 'ك'];

export function parseCsvList(raw) {
  return String(raw || '')
    .split(/[،,]+/)
    .map((s) => s.trim())
    .filter(Boolean);
}

export function parseLettersList(raw) {
  const tokens = String(raw || '')
    .split(/[\s،,]+/)
    .map((s) => s.trim())
    .filter(Boolean);
  if (tokens.length > 1) return tokens;
  return Array.from(String(raw || '').replace(/\s+/g, ''));
}

export function generateScrambledLetterPool(targetWord, qType) {
  const baseChars = Array.from(
    String(targetWord || '').trim().replace(/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\s]/g, ''),
  );
  if (baseChars.length < 2) return null;
  const extraCount = qType === 'word_wheel' ? Math.max(2, 7 - baseChars.length) : 2;
  const extras = ARABIC_DISTRACTORS.filter((c) => !baseChars.includes(c)).slice(0, Math.max(1, extraCount));
  const pool = [...baseChars, ...extras];
  for (let i = pool.length - 1; i > 0; i--) {
    const j = (i * 7 + 3) % (i + 1);
    [pool[i], pool[j]] = [pool[j], pool[i]];
  }
  return pool;
}

export function buildFallbackMcqOptions(qType, studioState) {
  let correctAns = 'الإجابة الصحيحة';
  if (qType === 'word_wheel' || qType === 'letter_tiles') {
    correctAns = document.getElementById('ps-word-target')?.value.trim() || correctAns;
  } else if (qType === 'mini_crossword') {
    correctAns = studioState.cwEntries.map((e) => e.word).filter(Boolean).join(' / ') || correctAns;
  } else if (qType === 'sequence_order') {
    correctAns = studioState.segments.map((s) => s.trim()).filter(Boolean).slice(0, 2).join(' ← ') || correctAns;
  } else if (qType === 'match_pairs') {
    const p0 = studioState.pairs[0];
    correctAns = p0?.left && p0?.right ? `${p0.left.trim()} — ${p0.right.trim()}` : correctAns;
  } else if (qType === 'true_false_swipe') {
    const isTrue = document.getElementById('ps-tf-istrue')?.value !== 'false';
    correctAns = isTrue ? 'العبارة صحيحة' : 'العبارة خاطئة';
  }
  return qType === 'true_false_swipe'
    ? [correctAns, correctAns === 'العبارة صحيحة' ? 'العبارة خاطئة' : 'العبارة صحيحة', 'غير ذلك', 'لا شيء مما ذكر']
    : [correctAns, 'خيار بديل أول', 'خيار بديل ثانٍ', 'خيار بديل ثالث'];
}

export function applyQuestionToStudioState(q, studioState) {
  const qType = String(q?.question_type || 'mcq').trim().toLowerCase();
  const p = q?.puzzle_payload && typeof q.puzzle_payload === 'object' ? q.puzzle_payload : {};
  document.getElementById('qz-q-type').value = qType;
  document.getElementById('qz-q-min-ver').value = String(q?.min_version_code ?? (qType === 'mcq' ? 1 : 29));

  if (qType === 'word_wheel' || qType === 'letter_tiles') {
    document.getElementById('ps-word-target').value = p.targetWord || p.target_word || '';
    const pool = qType === 'word_wheel' ? (p.wheelLetters || p.wheel_letters) : p.tiles;
    document.getElementById('ps-word-pool').value = Array.isArray(pool) ? pool.join(' ') : '';
    const acc = p.acceptedAnswers || p.accepted_answers;
    document.getElementById('ps-word-accepted').value = Array.isArray(acc) ? acc.join('، ') : '';
    const bon = p.bonusWords || p.bonus_words;
    document.getElementById('ps-word-bonus').value = Array.isArray(bon) ? bon.join('، ') : '';
  } else if (qType === 'mini_crossword') {
    document.getElementById('ps-cw-rows').value = String(p.rows ?? 5);
    document.getElementById('ps-cw-cols').value = String(p.cols ?? 5);
    if (Array.isArray(p.entries) && p.entries.length > 0) {
      studioState.cwEntries = p.entries.map((e, i) => ({
        id: e.id || `w${i + 1}`,
        word: e.word || '',
        clue: e.clue || '',
        row: Number(e.row ?? 0),
        col: Number(e.col ?? 0),
        isAcross: (e.isAcross ?? e.is_across) !== false,
      }));
    }
  } else if (qType === 'sequence_order') {
    document.getElementById('ps-seq-ref').value = p.reference || '';
    if (Array.isArray(p.segments) && p.segments.length >= 3) {
      studioState.segments = p.segments.map((s) => String(s ?? ''));
    }
  } else if (qType === 'match_pairs') {
    document.getElementById('ps-pairs-time').value = String(p.timeLimitSeconds ?? p.time_limit_seconds ?? 25);
    if (Array.isArray(p.pairs) && p.pairs.length >= 3) {
      studioState.pairs = p.pairs.map((pr, i) => ({
        id: pr.id || `p${i + 1}`,
        left: pr.left || '',
        right: pr.right || '',
      }));
    }
  } else if (qType === 'true_false_swipe') {
    document.getElementById('ps-tf-statement').value = p.statement || '';
    document.getElementById('ps-tf-istrue').value = p.isTrue === false ? 'false' : 'true';
    document.getElementById('ps-tf-note').value = p.correctionNote || p.correction_note || '';
  }
}

export function serializeAndValidateStudioPayload({ qType, catId, studioState, rawOptions, rawCorrectIdx }) {
  const isOasis = catId === 'puzzle_oasis';
  const nonEmptyOpts = rawOptions.filter((o) => o.length > 0);
  const minVer = Math.max(
    qType === 'mcq' ? 1 : 29,
    Number.parseInt(document.getElementById('qz-q-min-ver')?.value || '1', 10) || 1,
  );

  if (qType === 'mcq') {
    if (rawOptions.some((o) => !o)) {
      return { error: 'جميع الخيارات الأربعة مطلوبة لسؤال MCQ.' };
    }
    return {
      questionType: 'mcq',
      puzzlePayload: {},
      minVersionCode: minVer,
      options: rawOptions,
      correctIndex: rawCorrectIdx,
    };
  }

  let payload = {};
  if (qType === 'word_wheel' || qType === 'letter_tiles') {
    const targetWord = document.getElementById('ps-word-target').value.trim();
    const letters = parseLettersList(document.getElementById('ps-word-pool').value);
    const accepted = parseCsvList(document.getElementById('ps-word-accepted').value);
    const bonus = parseCsvList(document.getElementById('ps-word-bonus').value);
    payload = qType === 'word_wheel'
      ? {
          targetWord,
          wheelLetters: letters,
          acceptedAnswers: accepted.length ? accepted : [targetWord],
          ...(bonus.length ? { bonusWords: bonus } : {}),
        }
      : {
          targetWord,
          tiles: letters,
          acceptedAnswers: accepted.length ? accepted : [targetWord],
        };
  } else if (qType === 'mini_crossword') {
    payload = {
      rows: Number.parseInt(document.getElementById('ps-cw-rows').value || '5', 10) || 5,
      cols: Number.parseInt(document.getElementById('ps-cw-cols').value || '5', 10) || 5,
      entries: studioState.cwEntries.map((e, i) => ({
        id: e.id || `${e.isAcross ? 'a' : 'd'}${i + 1}`,
        word: String(e.word || '').trim(),
        clue: String(e.clue || '').trim(),
        row: Number(e.row || 0),
        col: Number(e.col || 0),
        isAcross: e.isAcross !== false,
      })),
    };
  } else if (qType === 'sequence_order') {
    const reference = document.getElementById('ps-seq-ref').value.trim();
    payload = {
      segments: studioState.segments.map((s) => s.trim()).filter(Boolean),
      ...(reference ? { reference } : {}),
    };
  } else if (qType === 'match_pairs') {
    payload = {
      timeLimitSeconds: Math.max(10, Math.min(90, Number.parseInt(document.getElementById('ps-pairs-time').value || '25', 10) || 25)),
      pairs: studioState.pairs.map((p, i) => ({
        id: p.id || `p${i + 1}`,
        left: String(p.left || '').trim(),
        right: String(p.right || '').trim(),
      })),
    };
  } else if (qType === 'true_false_swipe') {
    const correctionNote = document.getElementById('ps-tf-note').value.trim();
    payload = {
      statement: document.getElementById('ps-tf-statement').value.trim(),
      isTrue: document.getElementById('ps-tf-istrue').value !== 'false',
      ...(correctionNote ? { correctionNote } : {}),
    };
  }

  const errs = [];
  if (!validatePuzzlePayload('studio_draft', qType, payload, errs)) {
    return { error: errs[0] || 'بيانات اللغز غير مكتملة.' };
  }

  let finalOptions = rawOptions;
  let finalCorrect = rawCorrectIdx;
  if (isOasis && nonEmptyOpts.length === 0) {
    finalOptions = [];
    finalCorrect = 0;
  } else if (rawOptions.some((o) => !o)) {
    return {
      error: isOasis
        ? 'في واحة الألغاز: اترك جميع الخيارات الأربعة فارغة (0 خيارات) أو املأها بالكامل.'
        : 'يلزم ملء الخيارات الأربعة الاحتياطية (أو اضغط "🪄 توليد خيارات MCQ الاحتياطية").',
    };
  }

  return {
    questionType: qType,
    puzzlePayload: payload,
    minVersionCode: minVer,
    options: finalOptions,
    correctIndex: finalCorrect,
  };
}
