import { escapeHtml, formatDateDisplay } from '../core/ui_utils.js';
import { buildPlayerFeatureMatrixHtml } from './player_feature_matrix.js';

export function buildPlayersTemplate() {
  return `
    <div class="two-col-grid">
      <section class="panel glass-card">
        <div class="panel-header-row">
          <h2 class="panel-title">🔍 البحث عن لاعب وتصدير السجل</h2>
          <button id="btn-export-players-csv" class="btn btn-outline btn-sm" type="button">📥 تصدير CSV</button>
        </div>
        <div class="search-row mb-md">
          <input id="player-inspector-query" class="input" type="text" placeholder="اسم، بريد إلكتروني، كود SAH-XXXX أو اتركه فارغاً لأحدث اللاعبين..." />
          <button id="btn-inspector-search" class="btn btn-gold btn-sm" type="button">بحث</button>
        </div>
        <div id="inspector-results-list" class="items-list"></div>
      </section>

      <section class="stack-md">
        <div class="panel glass-card">
          <div class="panel-header-row">
            <h2 class="panel-title">🪪 بطاقة ملف ونشاط اللاعب الشاملة</h2>
            <div class="record-actions">
              <button id="btn-open-owner-player-chats" class="btn btn-outline btn-sm hidden" type="button">🔒 محادثات اللاعب</button>
              <button id="btn-target-player-msg" class="btn btn-outline btn-sm hidden" type="button">✉️ مراسلة</button>
            </div>
          </div>
          <div id="player-dossier-card" class="muted-text">اختر أي لاعب من قائمة البحث لعرض محفظته، الفتوحات، التحدي اليومي، الأصدقاء والمحادثات.</div>
        </div>

        <div class="panel glass-card">
          <h2 class="panel-title">🎁 منح تعويض آمن بسقف رقابي</h2>
          <p class="muted-text mb-md">الحدود القصوى للمعاملة الواحدة: 10,000 دينار، 100 ياقوتة، 5,000 نقطة خبرة مع توثيق السبب إلزامياً.</p>
          <form id="compensation-form" class="stack-sm">
            <input id="comp-user-id" type="hidden" />
            <div id="comp-target-label" class="selected-pill hidden"></div>
            <div class="form-row-3">
              <div class="form-group">
                <label class="field-label" for="comp-coins">دنانير (0..10000)</label>
                <input id="comp-coins" class="input" type="number" min="0" max="10000" value="0" />
              </div>
              <div class="form-group">
                <label class="field-label" for="comp-gems">ياقوت (0..100)</label>
                <input id="comp-gems" class="input" type="number" min="0" max="100" value="0" />
              </div>
              <div class="form-group">
                <label class="field-label" for="comp-xp">خبرة XP (0..5000)</label>
                <input id="comp-xp" class="input" type="number" min="0" max="5000" value="0" />
              </div>
            </div>
            <div class="form-group">
              <label class="field-label" for="comp-reason">سبب التعويض (إلزامي للتدقيق)</label>
              <input id="comp-reason" class="input" type="text" minlength="3" placeholder="مثال: تعويض عن انقطاع نزال أونلاين #..." required />
            </div>
            <button id="btn-grant-compensation" class="btn btn-gold btn-block" type="submit" disabled>منح التعويض وتسجيله في التدقيق</button>
          </form>
        </div>

        <div class="panel glass-card">
          <h2 class="panel-title">🛡️ الحظر ومصفوفة الصلاحيات السيادية الفردية</h2>
          <p class="muted-text mb-sm">حظر الحساب أو تخصيص أي ميزة بثلاث حالات (وراثة / منح استثنائي / منع فردي).</p>
          <form id="player-permissions-form" class="stack-sm">
            <input id="perm-user-id" type="hidden" />
            <div class="switch-row">
              <div>
                <strong>حظر الحساب بالكامل 🚫</strong>
                <p class="muted-text">منع اللاعب من تسجيل الدخول والمشاركة</p>
              </div>
              <label class="switch">
                <input id="perm-is-banned" type="checkbox" />
                <span class="slider"></span>
              </label>
            </div>
            <div class="form-row">
              <div class="form-group">
                <label class="field-label" for="perm-ban-duration">مدة الحظر</label>
                <select id="perm-ban-duration" class="input">
                  <option value="24">24 ساعة (يوم)</option>
                  <option value="168">7 أيام (أسبوع)</option>
                  <option value="720">30 يوماً (شهر)</option>
                  <option value="permanent">حظر دائم ⛔</option>
                </select>
              </div>
              <div class="form-group">
                <label class="field-label" for="perm-ban-reason">سبب الحظر</label>
                <input id="perm-ban-reason" class="input" type="text" placeholder="سبب الحظر الظاهر للاعب..." />
              </div>
            </div>
            <div class="form-group">
              <label class="field-label" for="perm-host-arena">استضافة البطولات الحية (Live Arena)</label>
              <select id="perm-host-arena" class="input">
                <option value="inherit">حسب السياسة العامة (افتراضي)</option>
                <option value="allowed">تفويض معلم — مسموح دائماً 🎓</option>
                <option value="denied">ممنوع فردياً 🚫</option>
              </select>
            </div>
            <div id="player-diwan-mute-box" class="selected-pill hidden">
              <span>اللاعب مكتوم في الديوان</span>
              <button id="btn-quick-unmute-web" class="btn btn-outline btn-sm" type="button">فك الكتم 🕊️</button>
            </div>
            ${buildPlayerFeatureMatrixHtml()}
            <div class="form-group">
              <label class="field-label" for="perm-notes">ملاحظات إدارية سرية</label>
              <input id="perm-notes" class="input" type="text" placeholder="ملاحظات المشرفين (لا تظهر للاعب)..." />
            </div>
            <button id="btn-save-player-perms" class="btn btn-gold btn-block" type="submit" disabled>حفظ الصلاحيات والمصفوفة الفردية</button>
          </form>
        </div>
      </section>
    </div>
  `;
}

export function renderInspectorListHtml(rows) {
  if (!rows.length) return '<p class="muted-text">لا توجد نتائج مطابقة.</p>';
  return rows
    .map((p, idx) => {
      const badge = p.is_guest ? 'ضيف 🎭' : escapeHtml(p.email || 'Google');
      return `
        <article class="record-card">
          <div class="record-top">
            <div>
              <strong>${escapeHtml(p.display_name || 'لاعب')}</strong>
              <div class="muted-text">${badge} ${p.player_code ? `• ${escapeHtml(p.player_code)}` : ''}</div>
            </div>
            <button class="btn btn-outline btn-sm" type="button" data-open-dossier="${idx}">فحص الملف</button>
          </div>
          <div class="record-actions muted-text">
            <span>🏆 ${escapeHtml(p.trophies ?? 1000)}</span>
            <span>⭐ م${escapeHtml(p.player_level ?? 1)}</span>
            <span>نقاط ${escapeHtml(p.total_score ?? 0)}</span>
            <span>${escapeHtml(p.app_version || '—')}</span>
          </div>
        </article>
      `;
    })
    .join('');
}

export function renderPlayerDossierHtml(d, name) {
  const dir = d?.directory || {};
  const prog = d?.progress || {};
  const lb = d?.leaderboard || {};
  const inv = Array.isArray(d?.inventory) ? d.inventory : [];
  const matches = Array.isArray(d?.recent_matches) ? d.recent_matches : [];
  const conquest = d?.conquest_summary || null;
  const oasis = d?.oasis_summary || null;
  const habit = d?.daily_habit_summary || {};
  const social = d?.social_summary || null;
  const overrides = d?.permissions?.feature_overrides || {};

  const overrideBadges = Object.entries(overrides).length
    ? Object.entries(overrides)
        .map(([k, v]) => `<span class="code-tag">${v ? '✅' : '🚫'} ${escapeHtml(k)}</span>`)
        .join(' ')
    : '<span class="muted-text">لا توجد تخصيصات فردية (وراثة كاملة)</span>';

  const invHtml = inv.length
    ? inv.slice(0, 10).map((i) => `<span class="code-tag">${escapeHtml(i.title || i.item_id)}</span>`).join(' ')
    : '<span class="muted-text">لا توجد مقتنيات</span>';

  const matchesHtml = matches.length
    ? matches.slice(0, 4).map((m) => `<div class="muted-text">• ${m.is_ghost_match ? '👻' : '⚔️'} نتيجة ${escapeHtml(m.my_score ?? 0)} (${escapeHtml(m.status)}) — ${escapeHtml(formatDateDisplay(m.created_at))}</div>`).join('')
    : '<div class="muted-text">لا توجد نزالات حديثة</div>';

  const conquestHtml = conquest
    ? `فصل ${escapeHtml(conquest.highest_chapter_unlocked ?? 1)} • ⭐ ${escapeHtml(conquest.total_stars ?? 0)} نجمة • ${escapeHtml(conquest.completed_stages_count ?? 0)} مرحلة • 🎁 ${escapeHtml(conquest.claimed_chests_count ?? 0)} صناديق`
    : 'لم يبدأ حملة الفتوحات بعد';

  const oasisHtml = oasis
    ? `مرحلة ${escapeHtml(oasis.highest_unlocked_stage ?? 1)} • ⭐ ${escapeHtml(oasis.total_stars ?? 0)} نجمة • ${escapeHtml(oasis.completed_stages_count ?? 0)} مرحلة مكتملة • 🧩 ${escapeHtml(oasis.total_puzzles_solved ?? 0)} لغز • 🔥 سلسلة ${escapeHtml(oasis.daily_puzzle_streak ?? 0)} يوم`
    : 'لم يبدأ واحة الألغاز والمعرفة بعد';

  const habitHtml = Object.keys(habit).length
    ? `🔥 سلسلة ${escapeHtml(habit.streak ?? 0)} (أفضل ${escapeHtml(habit.best_streak ?? 0)}) • ${escapeHtml(habit.total_days ?? 0)} يوماً • 🎁 ${escapeHtml(habit.weekly_chests ?? 0)} أسبوعي`
    : 'لا يوجد ملخص مزامَن بعد';

  const socialHtml = social
    ? `🤝 ${escapeHtml(social.friends_count ?? 0)} صديق • ✉️ ${escapeHtml(social.private_threads_count ?? 0)} محادثة خاصة (${escapeHtml(social.private_messages_sent ?? 0)} رسالة) • 🚨 بلاغات عليه: ${escapeHtml(social.private_reports_against ?? 0)} • ${social.guild_name ? `🛡️ ${escapeHtml(social.guild_name)} (${escapeHtml(social.guild_role)})` : 'بلا كتيبة'} • الخاص: ${social.allow_private_messages_from_friends ? 'مفتوح' : 'مغلق من اللاعب'}`
    : 'حساب ضيف (بلا نشاط اجتماعي سحابي)';

  return `
    <div><strong>${escapeHtml(name)}</strong> ${d?.player_code ? `<span class="code-tag">${escapeHtml(d.player_code)}</span>` : ''}</div>
    <div class="muted-text">${escapeHtml(dir.email || lb.email || 'ضيف محلي')} • آخر ظهور: ${escapeHtml(formatDateDisplay(dir.last_seen_at))} • نسخة ${escapeHtml(dir.app_version || '—')} (b${escapeHtml(dir.version_code ?? '?')})</div>
    <div class="dossier-grid">
      <div class="stat-chip"><span class="muted-text">المستوى</span><strong>م${escapeHtml(prog.player_level ?? lb.player_level ?? 1)}</strong></div>
      <div class="stat-chip"><span class="muted-text">النقاط XP</span><strong>${escapeHtml(prog.total_score ?? lb.score ?? 0)}</strong></div>
      <div class="stat-chip"><span class="muted-text">الكؤوس</span><strong>🏆 ${escapeHtml(lb.trophies ?? dir.trophies ?? 1000)}</strong></div>
      <div class="stat-chip"><span class="muted-text">الدنانير</span><strong>🪙 ${escapeHtml(prog.coins ?? 0)}</strong></div>
      <div class="stat-chip"><span class="muted-text">الياقوت</span><strong>💎 ${escapeHtml(prog.gems ?? 0)}</strong></div>
      <div class="stat-chip"><span class="muted-text">السلسلة</span><strong>🔥 ${escapeHtml(prog.win_streak ?? 0)}</strong></div>
    </div>
    <div class="mb-xs"><strong>🗺️ خريطة الفتوحات:</strong> <span class="muted-text">${conquestHtml}</span></div>
    <div class="mb-xs"><strong>🧩 واحة الألغاز والمعرفة:</strong> <span class="muted-text">${oasisHtml}</span></div>
    <div class="mb-xs"><strong>📅 تحدي اليوم ومهام الأسبوع:</strong> <span class="muted-text">${habitHtml}</span></div>
    <div class="mb-xs"><strong>💬 النشاط الاجتماعي:</strong> <span class="muted-text">${socialHtml}</span></div>
    <div class="mb-xs"><strong>🎛️ التخصيصات الفردية النشطة:</strong><div class="record-actions mt-xs">${overrideBadges}</div></div>
    <div class="mb-xs"><strong>المقتنيات (${inv.length}):</strong><div class="record-actions mt-xs">${invHtml}</div></div>
    <div><strong>آخر النزالات:</strong>${matchesHtml}</div>
  `;
}
