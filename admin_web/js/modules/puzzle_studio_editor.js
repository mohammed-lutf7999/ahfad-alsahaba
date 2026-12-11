import { showToast } from '../core/ui_utils.js';
import {
  applyQuestionToStudioState,
  buildFallbackMcqOptions,
  generateScrambledLetterPool,
  serializeAndValidateStudioPayload,
} from './puzzle_studio_serializer.js';
import {
  formatQuestionTypeBadge,
  renderCrosswordEntriesHtml,
  renderCrosswordGridPreviewHtml,
  renderMatchPairRowsHtml,
  renderSequenceRowsHtml,
} from './puzzle_studio_view.js';

const studioState = {
  mounted: false,
  cwEntries: [
    { id: 'a1', word: '', clue: '', row: 0, col: 0, isAcross: true },
    { id: 'd1', word: '', clue: '', row: 0, col: 0, isAcross: false },
  ],
  segments: ['', '', ''],
  pairs: [
    { id: 'p1', left: '', right: '' },
    { id: 'p2', left: '', right: '' },
    { id: 'p3', left: '', right: '' },
  ],
};

function getSelectedType() {
  return String(document.getElementById('qz-q-type')?.value || 'mcq').trim().toLowerCase();
}

function getSelectedCategory() {
  return String(document.getElementById('qz-q-cat')?.value || 'quran').trim().toLowerCase();
}

function renderCrosswordSection() {
  const listEl = document.getElementById('ps-cw-entries-list');
  const prevEl = document.getElementById('ps-cw-grid-preview');
  if (!listEl || !prevEl) return;
  listEl.innerHTML = renderCrosswordEntriesHtml(studioState.cwEntries);
  const rows = Number(document.getElementById('ps-cw-rows')?.value || 5);
  const cols = Number(document.getElementById('ps-cw-cols')?.value || 5);
  prevEl.innerHTML = renderCrosswordGridPreviewHtml(rows, cols, studioState.cwEntries);

  listEl.querySelectorAll('[data-cw-field]').forEach((el) => {
    el.addEventListener('input', () => {
      const entry = studioState.cwEntries[Number(el.dataset.idx)];
      if (!entry) return;
      const f = el.dataset.cwField;
      if (f === 'word') entry.word = el.value.trim();
      else if (f === 'clue') entry.clue = el.value;
      else if (f === 'row') entry.row = Number.parseInt(el.value || '0', 10) || 0;
      else if (f === 'col') entry.col = Number.parseInt(el.value || '0', 10) || 0;
      else if (f === 'dir') entry.isAcross = el.value !== 'down';
      const rNow = Number(document.getElementById('ps-cw-rows')?.value || 5);
      const cNow = Number(document.getElementById('ps-cw-cols')?.value || 5);
      prevEl.innerHTML = renderCrosswordGridPreviewHtml(rNow, cNow, studioState.cwEntries);
    });
  });

  listEl.querySelectorAll('button[data-cw-remove]').forEach((btn) => {
    btn.addEventListener('click', () => {
      if (studioState.cwEntries.length <= 1) return;
      studioState.cwEntries.splice(Number(btn.dataset.cwRemove), 1);
      renderCrosswordSection();
    });
  });
}

function renderSequenceSection() {
  const listEl = document.getElementById('ps-seq-list');
  if (!listEl) return;
  listEl.innerHTML = renderSequenceRowsHtml(studioState.segments);
  listEl.querySelectorAll('input[data-seq-idx]').forEach((inp) => {
    inp.addEventListener('input', () => {
      studioState.segments[Number(inp.dataset.seqIdx)] = inp.value;
    });
  });
  listEl.querySelectorAll('button[data-seq-remove]').forEach((btn) => {
    btn.addEventListener('click', () => {
      if (studioState.segments.length <= 3) {
        return showToast('يتطلب لغز الترتيب 3 مقاطع على الأقل.', true);
      }
      studioState.segments.splice(Number(btn.dataset.seqRemove), 1);
      renderSequenceSection();
    });
  });
}

function renderPairsSection() {
  const listEl = document.getElementById('ps-pairs-list');
  if (!listEl) return;
  listEl.innerHTML = renderMatchPairRowsHtml(studioState.pairs);
  listEl.querySelectorAll('input[data-pair-side]').forEach((inp) => {
    inp.addEventListener('input', () => {
      const pair = studioState.pairs[Number(inp.dataset.idx)];
      if (!pair) return;
      if (inp.dataset.pairSide === 'left') pair.left = inp.value;
      else pair.right = inp.value;
    });
  });
  listEl.querySelectorAll('button[data-pair-remove]').forEach((btn) => {
    btn.addEventListener('click', () => {
      if (studioState.pairs.length <= 3) {
        return showToast('يتطلب لغز التوصيل 3 أزواج على الأقل.', true);
      }
      studioState.pairs.splice(Number(btn.dataset.pairRemove), 1);
      renderPairsSection();
    });
  });
}

export function syncPuzzleStudioVisibility() {
  const qType = getSelectedType();
  const catId = getSelectedCategory();
  const isInteractive = qType !== 'mcq';
  const isOasis = catId === 'puzzle_oasis';

  document.getElementById('ps-panel-word')?.classList.toggle('hidden', qType !== 'word_wheel' && qType !== 'letter_tiles');
  document.getElementById('ps-word-bonus-wrap')?.classList.toggle('hidden', qType !== 'word_wheel');
  document.getElementById('ps-panel-crossword')?.classList.toggle('hidden', qType !== 'mini_crossword');
  document.getElementById('ps-panel-sequence')?.classList.toggle('hidden', qType !== 'sequence_order');
  document.getElementById('ps-panel-pairs')?.classList.toggle('hidden', qType !== 'match_pairs');
  document.getElementById('ps-panel-tf')?.classList.toggle('hidden', qType !== 'true_false_swipe');
  document.getElementById('ps-fallback-helper-row')?.classList.toggle('hidden', !isInteractive);

  const badge = document.getElementById('ps-mode-hint-badge');
  if (badge) {
    badge.textContent = isInteractive
      ? `${formatQuestionTypeBadge(qType)} • فردي (بناء 29+)`
      : 'وضع MCQ الكلاسيكي';
  }

  const minVerInput = document.getElementById('qz-q-min-ver');
  if (minVerInput) {
    const cur = Number.parseInt(minVerInput.value || '1', 10) || 1;
    if (isInteractive && cur < 29) minVerInput.value = '29';
    if (!isInteractive && cur === 29) minVerInput.value = '1';
  }

  const scopeSel = document.getElementById('qz-q-scope');
  if (scopeSel && isInteractive) scopeSel.value = 'solo_only';

  const hintEl = document.getElementById('ps-fallback-hint-text');
  if (hintEl) {
    hintEl.textContent = isOasis
      ? 'قسم واحة الألغاز: يمكنك ترك خيارات MCQ الـ 4 فارغة تماماً (0 خيارات).'
      : 'قسم مشترك مع النسخ القديمة: يلزم توفير 4 خيارات MCQ احتياطية (أو اضغط التوليد التلقائي).';
  }

  [0, 1, 2, 3].forEach((i) => {
    const optEl = document.getElementById(`qz-opt-${i}`);
    if (optEl) optEl.required = !(isInteractive && isOasis);
  });
}

export function resetPuzzleStudio() {
  const typeEl = document.getElementById('qz-q-type');
  if (typeEl) typeEl.value = 'mcq';
  const minVer = document.getElementById('qz-q-min-ver');
  if (minVer) minVer.value = '1';
  ['ps-word-target', 'ps-word-pool', 'ps-word-accepted', 'ps-word-bonus', 'ps-seq-ref', 'ps-tf-statement', 'ps-tf-note']
    .forEach((id) => {
      const el = document.getElementById(id);
      if (el) el.value = '';
    });
  studioState.cwEntries = [
    { id: 'a1', word: '', clue: '', row: 0, col: 0, isAcross: true },
    { id: 'd1', word: '', clue: '', row: 0, col: 0, isAcross: false },
  ];
  studioState.segments = ['', '', ''];
  studioState.pairs = [
    { id: 'p1', left: '', right: '' },
    { id: 'p2', left: '', right: '' },
    { id: 'p3', left: '', right: '' },
  ];
  renderCrosswordSection();
  renderSequenceSection();
  renderPairsSection();
  syncPuzzleStudioVisibility();
}

export function hydratePuzzleStudioFromQuestion(q) {
  resetPuzzleStudio();
  applyQuestionToStudioState(q, studioState);
  renderCrosswordSection();
  renderSequenceSection();
  renderPairsSection();
  syncPuzzleStudioVisibility();
}

export function extractValidatedQuestionPayload(rawOptions, rawCorrectIdx) {
  return serializeAndValidateStudioPayload({
    qType: getSelectedType(),
    catId: getSelectedCategory(),
    studioState,
    rawOptions,
    rawCorrectIdx,
  });
}

export function mountPuzzleStudio() {
  if (studioState.mounted) return;
  studioState.mounted = true;

  document.getElementById('qz-q-type')?.addEventListener('change', syncPuzzleStudioVisibility);
  document.getElementById('qz-q-cat')?.addEventListener('change', syncPuzzleStudioVisibility);
  document.getElementById('btn-ps-gen-letters')?.addEventListener('click', () => {
    const pool = generateScrambledLetterPool(document.getElementById('ps-word-target')?.value, getSelectedType());
    if (!pool) return showToast('اكتب الكلمة الهدف أولاً لتوليد الحروف المبعثرة.', true);
    document.getElementById('ps-word-pool').value = pool.join(' ');
  });
  document.getElementById('btn-ps-autofill-mcq')?.addEventListener('click', () => {
    const fallbacks = buildFallbackMcqOptions(getSelectedType(), studioState);
    fallbacks.forEach((val, idx) => {
      const el = document.getElementById(`qz-opt-${idx}`);
      if (el) el.value = val;
    });
    document.getElementById('qz-q-correct').value = '0';
    showToast('تم توليد خيارات MCQ الاحتياطية الأربعة ✨');
  });

  ['ps-cw-rows', 'ps-cw-cols'].forEach((id) => {
    document.getElementById(id)?.addEventListener('input', renderCrosswordSection);
  });
  document.getElementById('btn-ps-add-cw-entry')?.addEventListener('click', () => {
    studioState.cwEntries.push({
      id: `w${studioState.cwEntries.length + 1}`,
      word: '',
      clue: '',
      row: 0,
      col: 0,
      isAcross: true,
    });
    renderCrosswordSection();
  });
  document.getElementById('btn-ps-add-seq')?.addEventListener('click', () => {
    studioState.segments.push('');
    renderSequenceSection();
  });
  document.getElementById('btn-ps-add-pair')?.addEventListener('click', () => {
    studioState.pairs.push({ id: `p${studioState.pairs.length + 1}`, left: '', right: '' });
    renderPairsSection();
  });

  renderCrosswordSection();
  renderSequenceSection();
  renderPairsSection();
  syncPuzzleStudioVisibility();
}
