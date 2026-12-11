import { refreshAudit } from '../core/app_bus.js';
import { broadcastWebControlPing } from '../core/rest_broadcast.js';
import { adminState, getSupabase } from '../core/supabase_client.js';
import { escapeHtml, isValidHttpUrl, showToast } from '../core/ui_utils.js';
import { GLOBAL_FEATURE_FLAGS } from './feature_catalog.js';
import { updateTopbarReleaseStatus } from './overview_bar.js';

let mounted = false;

function renderFlagsGroup(group) {
  return GLOBAL_FEATURE_FLAGS.filter((f) => f.group === group)
    .map(
      (f) => `
        <div class="switch-card">
          <div>
            <strong>${escapeHtml(f.title)} <code class="code-tag">${escapeHtml(f.key)}</code></strong>
            <p class="muted-text">${escapeHtml(f.desc)}</p>
          </div>
          <label class="switch">
            <input id="${f.id}" type="checkbox" checked />
            <span class="slider"></span>
          </label>
        </div>
      `,
    )
    .join('');
}

function buildTemplate() {
  return `
    <form id="release-form" class="two-col-grid">
      <section class="stack-md">
        <div class="panel glass-card">
          <h2 class="panel-title">🛠️ وضع الصيانة والإصدارات</h2>
          <div class="switch-card danger-tint">
            <div>
              <strong>وضع الصيانة الطارئ (Maintenance Mode)</strong>
              <p class="muted-text">يُغلق التطبيق أمام اللاعبين باستثناء المشرفين ومختبري bypass_maintenance</p>
            </div>
            <label class="switch">
              <input id="rc-maintenance-mode" type="checkbox" />
              <span class="slider"></span>
            </label>
          </div>
          <div class="form-group">
            <label class="field-label" for="rc-maintenance-title">عنوان شاشة الصيانة</label>
            <input id="rc-maintenance-title" class="input" type="text" required />
          </div>
          <div class="form-group">
            <label class="field-label" for="rc-maintenance-message">رسالة الصيانة للاعبين</label>
            <textarea id="rc-maintenance-message" class="input" rows="2" required></textarea>
          </div>
          <div class="form-row">
            <div class="form-group">
              <label class="field-label" for="rc-min-version">الحد الأدنى الإلزامي (versionCode)</label>
              <input id="rc-min-version" class="input" type="number" min="1" required />
            </div>
            <div class="form-group">
              <label class="field-label" for="rc-latest-version">أحدث بناء اختياري (versionCode)</label>
              <input id="rc-latest-version" class="input" type="number" min="1" required />
            </div>
          </div>
          <div class="form-row">
            <div class="form-group">
              <label class="field-label" for="rc-latest-name">اسم الإصدار الأحدث (versionName)</label>
              <input id="rc-latest-name" class="input" type="text" required />
            </div>
            <div class="form-group">
              <label class="field-label" for="rc-update-url">رابط المتجر (https://)</label>
              <input id="rc-update-url" class="input" type="url" placeholder="https://play.google.com/..." />
            </div>
          </div>
          <div class="form-group">
            <label class="field-label" for="rc-update-title">عنوان نافذة التحديث</label>
            <input id="rc-update-title" class="input" type="text" required />
          </div>
          <div class="form-group">
            <label class="field-label" for="rc-update-message">رسالة ومحتوى التحديث</label>
            <textarea id="rc-update-message" class="input" rows="2" required></textarea>
          </div>
        </div>

        <div class="panel glass-card">
          <h2 class="panel-title">⚙️ الإعدادات الديناميكية التشغيلية وإعلان الديوان</h2>
          <p class="muted-text mb-sm">تُعدّل سحابياً دون تحديث التطبيق وتحافظ على توفير مساحة Supabase.</p>
          <div class="form-row">
            <div class="form-group">
              <label class="field-label" for="dyn-dm-ttl">حفظ رسائل الخاص (أيام: 3..90)</label>
              <input id="dyn-dm-ttl" class="input" type="number" min="3" max="90" value="14" />
            </div>
            <div class="form-group">
              <label class="field-label" for="dyn-dm-freeze">حفظ البلاغات (أيام: 7..180)</label>
              <input id="dyn-dm-freeze" class="input" type="number" min="7" max="180" value="30" />
            </div>
          </div>
          <div class="form-row-3">
            <div class="form-group">
              <label class="field-label" for="dyn-dm-rate">فاصل الرسائل (ث)</label>
              <input id="dyn-dm-rate" class="input" type="number" min="1" max="30" value="2" />
            </div>
            <div class="form-group">
              <label class="field-label" for="dyn-dm-chars">أقصى طول رسالة</label>
              <input id="dyn-dm-chars" class="input" type="number" min="50" max="500" value="300" />
            </div>
            <div class="form-group">
              <label class="field-label" for="dyn-max-friends">سقف الأصدقاء</label>
              <input id="dyn-max-friends" class="input" type="number" min="5" max="200" value="50" />
            </div>
          </div>
          <div class="form-group">
            <label class="field-label" for="dyn-pinned-diwan">📌 الإعلان المثبّت أعلى ديوان الأحفاد (اتركه فارغاً لإخفائه)</label>
            <input id="dyn-pinned-diwan" class="input" type="text" maxlength="180" placeholder="مثال: مرحباً بكم في مسابقة الجمعة الكبرى الليلة!" />
          </div>
          <button id="btn-save-dynamic-settings" class="btn btn-outline btn-block mt-xs" type="button">
            <span>⚙️</span>
            <span>حفظ الإعدادات الديناميكية وإعلان الديوان</span>
          </button>
        </div>
      </section>

      <section class="panel glass-card">
        <h2 class="panel-title">🎛️ أعلام الميزات الشاملة (${GLOBAL_FEATURE_FLAGS.length} ميزة)</h2>
        <p class="muted-text mb-sm">التحكم الفوري بجميع ميزات اللعب والمحتوى والمجتمع عبر كل الأجهزة.</p>
        <div class="field-label mb-xs">🎮 اللعب والمحتوى والأدوات (16 ميزة)</div>
        <div class="flags-list mb-md">${renderFlagsGroup('core')}</div>
        <div class="field-label mb-xs">💬 التواصل الاجتماعي والرقابة (8 ميزات)</div>
        <div class="flags-list">${renderFlagsGroup('social')}</div>

        <button id="btn-save-release" class="btn btn-gold btn-block mt-md" type="submit">
          <span>☁️</span>
          <span>حفظ ونشر الإصدار والأعلام الـ ${GLOBAL_FEATURE_FLAGS.length}</span>
        </button>
      </section>
    </form>
  `;
}

export function hydrateReleaseForm(rc) {
  if (!mounted || !rc) return;
  document.getElementById('rc-maintenance-mode').checked = Boolean(rc.maintenance_mode);
  document.getElementById('rc-maintenance-title').value = rc.maintenance_title ?? 'صيانة وتحسينات مؤقتة';
  document.getElementById('rc-maintenance-message').value = rc.maintenance_message ?? '';
  document.getElementById('rc-min-version').value = rc.min_version_code ?? 1;
  document.getElementById('rc-latest-version').value = rc.latest_version_code ?? 30;
  document.getElementById('rc-latest-name').value = rc.latest_version_name ?? '1.5.2';
  document.getElementById('rc-update-url').value = rc.update_url ?? '';
  document.getElementById('rc-update-title').value = rc.update_title ?? 'تحديث جديد متاح';
  document.getElementById('rc-update-message').value = rc.update_message ?? '';

  const flags = rc.feature_flags ?? {};
  for (const f of GLOBAL_FEATURE_FLAGS) {
    const el = document.getElementById(f.id);
    if (el) el.checked = flags[f.key] ?? true;
  }

  const dyn = rc.dynamic_settings ?? {};
  document.getElementById('dyn-dm-ttl').value = dyn.dm_ttl_days ?? 14;
  document.getElementById('dyn-dm-freeze').value = dyn.dm_report_freeze_days ?? 30;
  document.getElementById('dyn-dm-rate').value = dyn.dm_rate_limit_seconds ?? 2;
  document.getElementById('dyn-dm-chars').value = dyn.dm_max_chars ?? 300;
  document.getElementById('dyn-max-friends').value = dyn.max_friends_limit ?? 50;
  document.getElementById('dyn-pinned-diwan').value = rc.pinned_diwan_notice ?? '';

  updateTopbarReleaseStatus(rc);
}

async function handleSaveDynamicSettings() {
  const supabase = getSupabase();
  if (!supabase) return;
  const btn = document.getElementById('btn-save-dynamic-settings');
  btn.disabled = true;
  try {
    const payload = {
      dm_ttl_days: Number.parseInt(document.getElementById('dyn-dm-ttl').value, 10) || 14,
      dm_report_freeze_days: Number.parseInt(document.getElementById('dyn-dm-freeze').value, 10) || 30,
      dm_rate_limit_seconds: Number.parseInt(document.getElementById('dyn-dm-rate').value, 10) || 2,
      dm_max_chars: Number.parseInt(document.getElementById('dyn-dm-chars').value, 10) || 300,
      max_friends_limit: Number.parseInt(document.getElementById('dyn-max-friends').value, 10) || 50,
    };
    const pinnedNotice = document.getElementById('dyn-pinned-diwan').value.trim();
    const { data, error } = await supabase.rpc('admin_update_dynamic_settings', {
      p_dynamic_settings: payload,
      p_pinned_diwan_notice: pinnedNotice,
    });
    if (error) throw error;
    if (data) hydrateReleaseForm(data);
    broadcastWebControlPing('ALL');
    showToast('تم حفظ الإعدادات الديناميكية وإعلان الديوان ✅');
    await refreshAudit();
  } catch (err) {
    showToast(`فشل حفظ الإعدادات الديناميكية: ${err.message}`, true);
  } finally {
    btn.disabled = false;
  }
}

async function handleSaveRelease(e) {
  e.preventDefault();
  const supabase = getSupabase();
  if (!supabase) return;

  const minVer = Number.parseInt(document.getElementById('rc-min-version').value, 10);
  const latestVer = Number.parseInt(document.getElementById('rc-latest-version').value, 10);
  const latestName = document.getElementById('rc-latest-name').value.trim();
  const updateTitle = document.getElementById('rc-update-title').value.trim();
  const updateMessage = document.getElementById('rc-update-message').value.trim();
  const maintTitle = document.getElementById('rc-maintenance-title').value.trim();
  const maintMessage = document.getElementById('rc-maintenance-message').value.trim();
  const updateUrl = document.getElementById('rc-update-url').value.trim();

  if (!maintTitle || !maintMessage || !latestName || !updateTitle || !updateMessage) {
    showToast('تأكد من ملء جميع نصوص الصيانة والإصدار.', true);
    return;
  }
  if (!Number.isFinite(minVer) || minVer < 1 || !Number.isFinite(latestVer) || latestVer < minVer) {
    showToast('يجب أن يكون أحدث رقم بناء >= الحد الأدنى الإلزامي.', true);
    return;
  }
  if (updateUrl && !isValidHttpUrl(updateUrl)) {
    showToast('يجب أن يبدأ رابط المتجر بـ https:// أو http://', true);
    return;
  }

  const maint = document.getElementById('rc-maintenance-mode').checked;
  if (maint && !window.confirm('هل أنت متأكد من تفعيل وضع الصيانة الشامل لجميع اللاعبين؟')) {
    return;
  }

  const featureFlags = {};
  for (const f of GLOBAL_FEATURE_FLAGS) {
    featureFlags[f.key] = document.getElementById(f.id).checked;
  }

  const btn = document.getElementById('btn-save-release');
  btn.disabled = true;
  try {
    const { data, error } = await supabase.rpc('admin_upsert_release_config', {
      p_platform: 'android',
      p_min_version_code: minVer,
      p_latest_version_code: latestVer,
      p_latest_version_name: latestName,
      p_update_title: updateTitle,
      p_update_message: updateMessage,
      p_update_url: updateUrl || null,
      p_maintenance_mode: maint,
      p_maintenance_title: maintTitle,
      p_maintenance_message: maintMessage,
      p_feature_flags: featureFlags,
    });
    if (error) throw error;
    if (data) hydrateReleaseForm(data);
    broadcastWebControlPing('ALL');
    showToast('تم حفظ ونشر إعدادات الإصدار والأعلام الـ 24 ✅');
    await refreshAudit();
  } catch (err) {
    showToast(`فشل الحفظ: ${err.message}`, true);
  } finally {
    btn.disabled = false;
  }
}

export function mount(container) {
  if (mounted || !container) return;
  container.innerHTML = buildTemplate();
  document.getElementById('release-form').addEventListener('submit', handleSaveRelease);
  document.getElementById('btn-save-dynamic-settings').addEventListener('click', handleSaveDynamicSettings);
  mounted = true;
  if (adminState.lastOverview?.release_config) {
    hydrateReleaseForm(adminState.lastOverview.release_config);
  }
}

export async function load() {
  if (adminState.lastOverview?.release_config) {
    hydrateReleaseForm(adminState.lastOverview.release_config);
  }
}
