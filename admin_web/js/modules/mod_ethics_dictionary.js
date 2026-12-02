import { refreshAudit } from '../core/app_bus.js';
import { broadcastWebControlPing } from '../core/rest_broadcast.js';
import { getSupabase } from '../core/supabase_client.js';
import { escapeHtml, showToast } from '../core/ui_utils.js';

const MATCH_MODE_LABELS = {
  exact_word: 'كلمة مطابقة (آمنة)',
  root_substring: 'جذر / جزء كلمة',
  regex_guard: 'تعبير نمطي Regex',
};

const DIALECT_LABELS = {
  general: 'عام',
  yemen: 'يمني',
  gulf: 'خليجي',
  levant: 'شامي',
  egypt: 'مصري',
  maghreb: 'مغاربي',
  english: 'إنجليزي',
  links: 'روابط وأرقام',
};

const state = { mounted: false, banned: [], whitelist: [], version: 1, search: '' };

function buildTemplate() {
  return `
    <section class="stack-md">
      <div class="panel glass-card">
        <div class="panel-header-row">
          <h2 class="panel-title">🧪 مختبر الجمل الحي (فلتر الأخلاق السحابي)</h2>
          <span id="ethics-ver-pill" class="badge-pill">v1</span>
        </div>
        <p class="muted-text mb-sm">جرّب أي جملة قبل نشر التحديث للتأكد من حجب الألفاظ المسيئة وعدم وجود حظر خاطئ للكلمات السليمة (مثل: اكسب، مكسرات، مكتبة).</p>
        <div class="search-row mb-sm">
          <input id="ethics-test-input" class="input" type="text" maxlength="300" placeholder="اكتب جملة لاختبارها على المحرك السحابي..." />
          <button id="btn-ethics-test-run" class="btn btn-gold btn-sm" type="button">فحص الجملة</button>
        </div>
        <div id="ethics-test-result" class="muted-text">أدخل نصاً واضغط «فحص الجملة» لعرض النتيجة والنص المُطبَّع.</div>
      </div>

      <div class="panel glass-card">
        <h2 class="panel-title">🚫 إضافة لفظ محظور جديد</h2>
        <form id="ethics-add-banned-form" class="stack-sm">
          <div class="form-row-3">
            <div class="form-group">
              <label class="field-label" for="ethics-new-word">الكلمة أو النمط</label>
              <input id="ethics-new-word" class="input" type="text" minlength="2" maxlength="80" placeholder="اكتب الكلمة..." required />
            </div>
            <div class="form-group">
              <label class="field-label" for="ethics-new-mode">نمط المطابقة</label>
              <select id="ethics-new-mode" class="input">
                <option value="exact_word">كلمة مطابقة (موصى به)</option>
                <option value="root_substring">جذر / جزء كلمة</option>
                <option value="regex_guard">تعبير نمطي Regex</option>
              </select>
            </div>
            <div class="form-group">
              <label class="field-label" for="ethics-new-dialect">اللهجة / التصنيف</label>
              <select id="ethics-new-dialect" class="input">
                <option value="general">عام</option>
                <option value="yemen">يمني</option>
                <option value="gulf">خليجي</option>
                <option value="levant">شامي</option>
                <option value="egypt">مصري</option>
                <option value="maghreb">مغاربي</option>
                <option value="english">إنجليزي</option>
                <option value="links">روابط وأرقام</option>
              </select>
            </div>
          </div>
          <button id="btn-ethics-add-banned" class="btn btn-gold btn-block" type="submit">إضافة الكلمة وتحديث الأجهزة فوراً</button>
        </form>
      </div>

      <div class="panel glass-card">
        <h2 class="panel-title">✅ القائمة البيضاء (استثناءات الكلمات السليمة)</h2>
        <form id="ethics-add-whitelist-form" class="search-row mb-sm">
          <input id="ethics-white-word" class="input" type="text" minlength="2" maxlength="80" placeholder="كلمة سليمة تُستثنى من الحظر (مثل: اكسب)..." required />
          <input id="ethics-white-note" class="input" type="text" maxlength="120" placeholder="ملاحظة قصيرة (اختياري)" />
          <button id="btn-ethics-add-white" class="btn btn-outline btn-sm" type="submit">إضافة للاستثناءات</button>
        </form>
        <div id="ethics-whitelist-list" class="items-list"></div>
      </div>
    </section>

    <section class="panel glass-card">
      <div class="panel-header-row">
        <h2 class="panel-title">🛡️ موسوعة الألفاظ المحظورة</h2>
        <span id="ethics-banned-count-pill" class="badge-pill">0</span>
      </div>
      <div class="search-row mb-sm">
        <input id="ethics-search-input" class="input" type="text" placeholder="تصفية الكلمات بالاسم أو اللهجة..." />
        <button id="btn-ethics-reload" class="btn btn-outline btn-sm" type="button">تحديث</button>
      </div>
      <div id="ethics-banned-list" class="items-list"></div>
    </section>
  `;
}

function renderLists() {
  document.getElementById('ethics-ver-pill').textContent = `إصدار #${state.version}`;
  document.getElementById('ethics-banned-count-pill').textContent = state.banned.length;

  const q = state.search.trim().toLowerCase();
  const filtered = q
    ? state.banned.filter((w) =>
        String(w.word || '').toLowerCase().includes(q)
        || String(w.dialect_tag || '').toLowerCase().includes(q)
        || String(w.match_mode || '').toLowerCase().includes(q),
      )
    : state.banned;

  const bannedEl = document.getElementById('ethics-banned-list');
  if (!filtered.length) {
    bannedEl.innerHTML = '<p class="muted-text">لا توجد كلمات مطابقة للبحث.</p>';
  } else {
    bannedEl.innerHTML = filtered
      .map((w) => `
        <article class="record-card ${w.is_active ? '' : 'muted-card'}">
          <div class="record-top">
            <div>
              <strong>${escapeHtml(w.word)}</strong>
              <div class="muted-text">
                ${escapeHtml(MATCH_MODE_LABELS[w.match_mode] || w.match_mode)} • ${escapeHtml(DIALECT_LABELS[w.dialect_tag] || w.dialect_tag)}
                • ${w.is_active ? 'مفعّل' : 'موقوف مؤقتاً'}
              </div>
            </div>
            <div class="record-actions">
              <button class="btn btn-outline btn-sm" type="button" data-ethics-toggle="${escapeHtml(w.id)}">
                ${w.is_active ? 'إيقاف' : 'تفعيل'}
              </button>
              <button class="btn btn-danger-outline btn-sm" type="button" data-ethics-del-banned="${escapeHtml(w.id)}">حذف</button>
            </div>
          </div>
        </article>
      `)
      .join('');

    bannedEl.querySelectorAll('button[data-ethics-toggle]').forEach((b) =>
      b.addEventListener('click', () => manageWord({ p_target: 'banned', p_action: 'toggle', p_id: Number(b.dataset.ethicsToggle) })),
    );
    bannedEl.querySelectorAll('button[data-ethics-del-banned]').forEach((b) =>
      b.addEventListener('click', () => {
        if (window.confirm('تأكيد حذف هذه الكلمة من قاموس الحظر؟')) {
          manageWord({ p_target: 'banned', p_action: 'delete', p_id: Number(b.dataset.ethicsDelBanned) });
        }
      }),
    );
  }

  const whiteEl = document.getElementById('ethics-whitelist-list');
  if (!state.whitelist.length) {
    whiteEl.innerHTML = '<p class="muted-text">لا توجد استثناءات مضافة.</p>';
  } else {
    whiteEl.innerHTML = state.whitelist
      .map((w) => `
        <article class="record-card">
          <div class="record-top">
            <div>
              <strong>${escapeHtml(w.word)}</strong>
              ${w.note ? `<div class="muted-text">${escapeHtml(w.note)}</div>` : ''}
            </div>
            <button class="btn btn-danger-outline btn-sm" type="button" data-ethics-del-white="${escapeHtml(w.id)}">حذف</button>
          </div>
        </article>
      `)
      .join('');

    whiteEl.querySelectorAll('button[data-ethics-del-white]').forEach((b) =>
      b.addEventListener('click', () => manageWord({ p_target: 'whitelist', p_action: 'delete', p_id: Number(b.dataset.ethicsDelWhite) })),
    );
  }
}

function hydrateData(data) {
  state.version = Number(data?.ethics_version || 1);
  state.banned = Array.isArray(data?.banned_words) ? data.banned_words : [];
  state.whitelist = Array.isArray(data?.whitelist_words) ? data.whitelist_words : [];
  renderLists();
}

async function manageWord(params) {
  const client = getSupabase();
  if (!client) return;
  try {
    const { data, error } = await client.rpc('admin_manage_ethics_word', params);
    if (error) throw error;
    hydrateData(data);
    showToast('تم تحديث موسوعة الأخلاق ورفع الإصدار السحابي ✅');
    broadcastWebControlPing('ALL');
    await refreshAudit();
  } catch (err) {
    showToast(`فشل تحديث القاموس: ${err.message}`, true);
  }
}

async function runSentenceTest() {
  const client = getSupabase();
  const input = document.getElementById('ethics-test-input');
  const out = document.getElementById('ethics-test-result');
  const text = input?.value?.trim() || '';
  if (!client || !text) {
    showToast('اكتب جملة لاختبارها أولاً.', true);
    return;
  }
  try {
    const { data, error } = await client.rpc('admin_test_ethics_text', { p_text: text });
    if (error) throw error;
    const blocked = Boolean(data?.blocked);
    out.innerHTML = `
      <div class="record-card ${blocked ? 'danger-tint' : ''}">
        <strong>${blocked ? '🚫 محظور (Blocked)' : '✅ سليم ومسموح (Allowed)'}</strong>
        <div class="muted-text mt-xs">
          السبب / القاعدة: ${escapeHtml(data?.reason || 'لا يوجد')}
          ${data?.matched_word ? ` • الكلمة المطابقة: <strong>${escapeHtml(data.matched_word)}</strong> (${escapeHtml(data.match_mode || '')})` : ''}
        </div>
        <div class="muted-text mt-xs">النص المُطبَّع: <code>${escapeHtml(data?.normalized || '')}</code></div>
      </div>
    `;
  } catch (err) {
    showToast(`تعذر تشغيل المختبر: ${err.message}`, true);
  }
}

export async function loadEthicsDictionary() {
  const client = getSupabase();
  if (!client) return;
  try {
    const { data, error } = await client.rpc('admin_list_ethics_dictionary');
    if (error) throw error;
    hydrateData(data);
  } catch (err) {
    showToast(`تعذر تحميل موسوعة الأخلاق: ${err.message}`, true);
  }
}

export function mountEthicsDictionary(container) {
  if (state.mounted || !container) return;
  container.innerHTML = buildTemplate();
  state.mounted = true;

  document.getElementById('btn-ethics-test-run').addEventListener('click', runSentenceTest);
  document.getElementById('ethics-test-input').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      runSentenceTest();
    }
  });

  document.getElementById('ethics-add-banned-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const wordEl = document.getElementById('ethics-new-word');
    const word = wordEl.value.trim();
    if (word.length < 2) return;
    await manageWord({
      p_target: 'banned',
      p_action: 'add',
      p_word: word,
      p_match_mode: document.getElementById('ethics-new-mode').value,
      p_dialect_tag: document.getElementById('ethics-new-dialect').value,
    });
    wordEl.value = '';
  });

  document.getElementById('ethics-add-whitelist-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const wordEl = document.getElementById('ethics-white-word');
    const noteEl = document.getElementById('ethics-white-note');
    const word = wordEl.value.trim();
    if (word.length < 2) return;
    await manageWord({
      p_target: 'whitelist',
      p_action: 'add',
      p_word: word,
      p_note: noteEl.value.trim(),
    });
    wordEl.value = '';
    noteEl.value = '';
  });

  document.getElementById('ethics-search-input').addEventListener('input', (e) => {
    state.search = e.target.value || '';
    renderLists();
  });
  document.getElementById('btn-ethics-reload').addEventListener('click', loadEthicsDictionary);
}
