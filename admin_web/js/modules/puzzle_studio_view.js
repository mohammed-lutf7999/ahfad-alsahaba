import { escapeHtml } from '../core/ui_utils.js';

export const PUZZLE_MODES = [
  { id: 'mcq', label: '❓ اختيار من متعدد (MCQ)', badge: '❓ MCQ' },
  { id: 'word_wheel', label: '🎡 عجلة الحروف (word_wheel)', badge: '🎡 عجلة الحروف' },
  { id: 'mini_crossword', label: '🏁 الكلمات المتقاطعة (mini_crossword)', badge: '🏁 متقاطعة' },
  { id: 'letter_tiles', label: '🔤 تركيب الحروف (letter_tiles)', badge: '🔤 تركيب الحروف' },
  { id: 'sequence_order', label: '📜 ترتيب المقاطع (sequence_order)', badge: '📜 ترتيب المقاطع' },
  { id: 'match_pairs', label: '🔗 وصل الأزواج (match_pairs)', badge: '🔗 وصل الأزواج' },
  { id: 'true_false_swipe', label: '⚡ صح أم خطأ السريع (true_false_swipe)', badge: '⚡ صح أم خطأ' },
];

const MODE_BADGE_MAP = new Map(PUZZLE_MODES.map((m) => [m.id, m.badge]));

export function formatQuestionTypeBadge(qType) {
  const key = String(qType || 'mcq').trim().toLowerCase();
  return MODE_BADGE_MAP.get(key) || '❓ MCQ';
}

export function summarizeQuestionAnswerHtml(q) {
  const qType = String(q?.question_type || 'mcq').trim().toLowerCase();
  const p = q?.puzzle_payload && typeof q.puzzle_payload === 'object' ? q.puzzle_payload : {};
  const opts = Array.isArray(q?.options) ? q.options : [];
  const fallbackAns = opts[q?.correct_index ?? 0] ?? '';

  if (qType === 'word_wheel' || qType === 'letter_tiles') {
    const target = p.targetWord || p.target_word || fallbackAns;
    const pool = p.wheelLetters || p.wheel_letters || p.tiles || [];
    return `🎯 الكلمة: <strong>${escapeHtml(target)}</strong> • الحروف (${escapeHtml(pool.length)})`;
  }
  if (qType === 'mini_crossword') {
    const entries = Array.isArray(p.entries) ? p.entries : [];
    const words = entries.map((e) => e?.word).filter(Boolean).join('، ');
    return `🏁 شبكة ${escapeHtml(p.rows ?? 5)}×${escapeHtml(p.cols ?? 5)} (${entries.length} كلمات): ${escapeHtml(words)}`;
  }
  if (qType === 'sequence_order') {
    const segs = Array.isArray(p.segments) ? p.segments : [];
    return `📜 ترتيب (${segs.length} مقاطع): ${escapeHtml(segs.slice(0, 3).join(' ← '))}`;
  }
  if (qType === 'match_pairs') {
    const pairs = Array.isArray(p.pairs) ? p.pairs : [];
    return `🔗 توصيل (${pairs.length} أزواج • ${escapeHtml(p.timeLimitSeconds ?? 25)}ث)`;
  }
  if (qType === 'true_false_swipe') {
    const verdict = p.isTrue === false ? 'خطأ ❌' : 'صح ✅';
    return `⚡ الحكم: <strong>${verdict}</strong> — ${escapeHtml(p.statement || '')}`;
  }
  return `✅ الصحيح (${escapeHtml(q?.correct_index ?? 0)}): ${escapeHtml(fallbackAns)}`;
}

export function buildPuzzleStudioTemplateHtml() {
  const optsHtml = PUZZLE_MODES
    .map((m) => `<option value="${escapeHtml(m.id)}">${escapeHtml(m.label)}</option>`)
    .join('');

  return `
    <div class="record-card stack-sm" id="puzzle-studio-box" style="border-right:3px solid #d4af37;">
      <div class="panel-header-row">
        <strong>🧩 استوديو الألغاز المرئي (Puzzle Studio)</strong>
        <span id="ps-mode-hint-badge" class="badge-pill">وضع MCQ الكلاسيكي</span>
      </div>
      <div class="form-row">
        <div class="form-group">
          <label class="field-label" for="qz-q-type">نوع السؤال / النمط التفاعلي</label>
          <select id="qz-q-type" class="input">${optsHtml}</select>
        </div>
        <div class="form-group">
          <label class="field-label" for="qz-q-min-ver">أدنى رقم بناء (min_version_code)</label>
          <input id="qz-q-min-ver" class="input" type="number" min="1" max="999" value="1" />
        </div>
      </div>

      <div id="ps-panel-word" class="stack-sm hidden">
        <div class="form-row">
          <div class="form-group">
            <label class="field-label" for="ps-word-target">الكلمة الهدف (الإجابة)</label>
            <input id="ps-word-target" class="input" type="text" placeholder="مثال: القادسية أو الخوارزمي" />
          </div>
          <div class="form-group">
            <label class="field-label" for="ps-word-pool">حروف العجلة / الرقعة (افصل بمسافة أو فاصلة)</label>
            <div class="search-row">
              <input id="ps-word-pool" class="input" type="text" placeholder="ا ل ق ا د س ي ة م ر" />
              <button id="btn-ps-gen-letters" class="btn btn-outline btn-sm" type="button">⚡ توليد</button>
            </div>
          </div>
        </div>
        <div class="form-row">
          <div class="form-group">
            <label class="field-label" for="ps-word-accepted">إجابات مقبولة إضافية (اختياري، مفصولة بفاصلة)</label>
            <input id="ps-word-accepted" class="input" type="text" placeholder="قادسية, القادسية" />
          </div>
          <div id="ps-word-bonus-wrap" class="form-group">
            <label class="field-label" for="ps-word-bonus">كلمات إضافية مكافئة للعجلة (اختياري)</label>
            <input id="ps-word-bonus" class="input" type="text" placeholder="أسد, قدس" />
          </div>
        </div>
      </div>

      <div id="ps-panel-crossword" class="stack-sm hidden">
        <div class="form-row">
          <div class="form-group">
            <label class="field-label" for="ps-cw-rows">عدد الصفوف (3..7)</label>
            <input id="ps-cw-rows" class="input" type="number" min="3" max="7" value="5" />
          </div>
          <div class="form-group">
            <label class="field-label" for="ps-cw-cols">عدد الأعمدة (3..7)</label>
            <input id="ps-cw-cols" class="input" type="number" min="3" max="7" value="5" />
          </div>
        </div>
        <div class="panel-header-row">
          <span class="field-label">كلمات الشبكة وتلميحاتها (الصف والعمود يبدآن من 0)</span>
          <button id="btn-ps-add-cw-entry" class="btn btn-outline btn-sm" type="button">+ إضافة كلمة</button>
        </div>
        <div id="ps-cw-entries-list" class="stack-sm"></div>
        <div id="ps-cw-grid-preview" class="muted-text"></div>
      </div>

      <div id="ps-panel-sequence" class="stack-sm hidden">
        <div class="form-group">
          <label class="field-label" for="ps-seq-ref">المرجع / المصدر (آية، حديث، أو تسلسل تاريخي)</label>
          <input id="ps-seq-ref" class="input" type="text" placeholder="مثال: سورة العلق أو مراحل فتح الأندلس" />
        </div>
        <div class="panel-header-row">
          <span class="field-label">المقاطع بالترتيب الصحيح (3 مقاطع على الأقل — يبعثرها التطبيق تلقائياً)</span>
          <button id="btn-ps-add-seq" class="btn btn-outline btn-sm" type="button">+ إضافة مقطع</button>
        </div>
        <div id="ps-seq-list" class="stack-sm"></div>
      </div>

      <div id="ps-panel-pairs" class="stack-sm hidden">
        <div class="form-group">
          <label class="field-label" for="ps-pairs-time">المهلة الزمنية بالثواني (10..90)</label>
          <input id="ps-pairs-time" class="input" type="number" min="10" max="90" value="25" />
        </div>
        <div class="panel-header-row">
          <span class="field-label">الأزواج المترابطة (3 أزواج على الأقل)</span>
          <button id="btn-ps-add-pair" class="btn btn-outline btn-sm" type="button">+ إضافة زوج</button>
        </div>
        <div id="ps-pairs-list" class="stack-sm"></div>
      </div>

      <div id="ps-panel-tf" class="stack-sm hidden">
        <div class="form-group">
          <label class="field-label" for="ps-tf-statement">العبارة المعروضة على البطاقة القابلة للسحب</label>
          <textarea id="ps-tf-statement" class="input" rows="2" placeholder="مثال: أسس الخوارزمي علم الجبر في بيت الحكمة ببغداد."></textarea>
        </div>
        <div class="form-row">
          <div class="form-group">
            <label class="field-label" for="ps-tf-istrue">الحكم الصحيح</label>
            <select id="ps-tf-istrue" class="input">
              <option value="true">صحيحة ✅ (سحب لليمين)</option>
              <option value="false">خاطئة ❌ (سحب لليسار)</option>
            </select>
          </div>
          <div class="form-group">
            <label class="field-label" for="ps-tf-note">تصويب / فائدة بعد السحب (اختياري)</label>
            <input id="ps-tf-note" class="input" type="text" placeholder="توضيح مختصر للاعب..." />
          </div>
        </div>
      </div>

      <div id="ps-fallback-helper-row" class="panel-header-row hidden">
        <span id="ps-fallback-hint-text" class="muted-text">خيارات MCQ الاحتياطية تحمي الإصدارات القديمة.</span>
        <button id="btn-ps-autofill-mcq" class="btn btn-outline btn-sm" type="button">🪄 توليد خيارات MCQ الاحتياطية</button>
      </div>
    </div>
  `;
}

export function renderCrosswordEntriesHtml(entries) {
  return entries
    .map(
      (e, idx) => `
      <div class="record-card stack-sm" data-cw-idx="${idx}">
        <div class="form-row-3">
          <input class="input" type="text" data-cw-field="word" data-idx="${idx}" placeholder="الكلمة (مثال: بدر)" value="${escapeHtml(e.word || '')}" />
          <input class="input" type="number" min="0" max="6" data-cw-field="row" data-idx="${idx}" placeholder="صف (0..6)" value="${escapeHtml(e.row ?? 0)}" />
          <input class="input" type="number" min="0" max="6" data-cw-field="col" data-idx="${idx}" placeholder="عمود (0..6)" value="${escapeHtml(e.col ?? 0)}" />
        </div>
        <div class="search-row">
          <select class="input compact-select" data-cw-field="dir" data-idx="${idx}">
            <option value="across" ${e.isAcross !== false ? 'selected' : ''}>أفقي ↔</option>
            <option value="down" ${e.isAcross === false ? 'selected' : ''}>عمودي ↕</option>
          </select>
          <input class="input" type="text" data-cw-field="clue" data-idx="${idx}" placeholder="التلميح المعرفي للكلمة..." value="${escapeHtml(e.clue || '')}" />
          <button class="btn btn-danger btn-sm" type="button" data-cw-remove="${idx}">✕</button>
        </div>
      </div>
    `,
    )
    .join('');
}

export function renderCrosswordGridPreviewHtml(rows, cols, entries) {
  const rCount = Math.max(3, Math.min(7, Number(rows) || 5));
  const cCount = Math.max(3, Math.min(7, Number(cols) || 5));
  const grid = Array.from({ length: rCount }, () => Array(cCount).fill(null));
  const conflicts = new Set();
  let outOfBounds = '';

  const strip = (w) => Array.from(String(w || '').replace(/[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\s]/g, ''));
  const norm = (c) => String(c || '').replace(/[أإآٱ]/g, 'ا').replace(/ة/g, 'ه').replace(/[ىئ]/g, 'ي').replace(/ؤ/g, 'و');

  for (const e of entries) {
    const chars = strip(e.word);
    const r0 = Number(e.row) || 0;
    const c0 = Number(e.col) || 0;
    const across = e.isAcross !== false;
    for (let i = 0; i < chars.length; i++) {
      const r = across ? r0 : r0 + i;
      const c = across ? c0 + i : c0;
      if (r < 0 || r >= rCount || c < 0 || c >= cCount) {
        outOfBounds = `⚠️ الكلمة "${e.word}" تتجاوز حدود الشبكة (${rCount}×${cCount}) عند (${r},${c}).`;
        continue;
      }
      if (grid[r][c] !== null && norm(grid[r][c]) !== norm(chars[i])) {
        conflicts.add(`${r},${c}`);
      }
      grid[r][c] = chars[i];
    }
  }

  const cellsHtml = grid
    .map((rowArr, r) =>
      rowArr
        .map((ch, c) => {
          const bad = conflicts.has(`${r},${c}`);
          const bg = bad ? '#7f1d1d' : ch ? 'rgba(212,175,55,0.22)' : 'rgba(255,255,255,0.04)';
          const border = bad ? '#ef4444' : ch ? '#d4af37' : 'rgba(255,255,255,0.1)';
          return `<span style="display:inline-flex;width:30px;height:30px;align-items:center;justify-content:center;border:1px solid ${border};border-radius:6px;background:${bg};font-weight:700;color:#fff;">${escapeHtml(ch || '·')}</span>`;
        })
        .join(''),
    )
    .map((rowHtml) => `<div style="display:flex;gap:4px;direction:ltr;justify-content:center;">${rowHtml}</div>`)
    .join('');

  const statusHtml = outOfBounds
    ? `<div style="color:#f87171;margin-top:4px;">${escapeHtml(outOfBounds)}</div>`
    : conflicts.size > 0
      ? '<div style="color:#f87171;margin-top:4px;">❌ يوجد تعارض حروف في خانة التقاطع الحمراء!</div>'
      : '<div style="color:#34d399;margin-top:4px;">✅ معاينة الشبكة السليمة (اتجاه الفهارس 0..N-1 من اليسار للأعلى كما في المحرك)</div>';

  return `<div style="display:flex;flex-direction:column;gap:4px;margin-top:4px;">${cellsHtml}</div>${statusHtml}`;
}

export function renderSequenceRowsHtml(segments) {
  return segments
    .map(
      (seg, idx) => `
      <div class="search-row">
        <span class="badge-pill">${idx + 1}</span>
        <input class="input" type="text" data-seq-idx="${idx}" placeholder="المقطع رقم ${idx + 1} بالترتيب الصحيح..." value="${escapeHtml(seg)}" />
        <button class="btn btn-danger btn-sm" type="button" data-seq-remove="${idx}">✕</button>
      </div>
    `,
    )
    .join('');
}

export function renderMatchPairRowsHtml(pairs) {
  return pairs
    .map(
      (p, idx) => `
      <div class="search-row">
        <input class="input" type="text" data-pair-side="left" data-idx="${idx}" placeholder="العنصر الأيمن (مثال: الخوارزمي)" value="${escapeHtml(p.left || '')}" />
        <span class="muted-text">↔</span>
        <input class="input" type="text" data-pair-side="right" data-idx="${idx}" placeholder="المقابل الصحيح (مثال: علم الجبر)" value="${escapeHtml(p.right || '')}" />
        <button class="btn btn-danger btn-sm" type="button" data-pair-remove="${idx}">✕</button>
      </div>
    `,
    )
    .join('');
}
