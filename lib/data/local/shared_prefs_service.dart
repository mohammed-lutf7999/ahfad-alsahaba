import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/player_profile_model.dart';
import '../models/question_model.dart';

class SharedPrefsService {
  static SharedPreferences? _prefs;

  static const String _keySoundEnabled = 'sound_enabled';
  static const String _keyVibrationEnabled = 'vibration_enabled';
  static const String _keyHasSeenTutorial = 'has_seen_tutorial';
  static const String _keyCachedInboxJson = 'cached_royal_inbox_json';
  static const String _keyWiseTeacherEnabled = 'wise_teacher_enabled';

  static Future<void> init({bool forceReload = false}) async {
    if (_prefs != null && !forceReload) return;
    _prefs = await SharedPreferences.getInstance();
  }

  static Future<SharedPreferences> get _instance async {
    if (_prefs == null) {
      await init();
    }
    return _prefs!;
  }

  // Settings
  static bool getSoundEnabled() => _prefs?.getBool(_keySoundEnabled) ?? true;
  static Future<void> setSoundEnabled(bool value) async => await _prefs?.setBool(_keySoundEnabled, value);
  // Alias for legacy support
  static Future<void> saveSoundEnabled(bool value) => setSoundEnabled(value);

  static bool getVibrationEnabled() => _prefs?.getBool(_keyVibrationEnabled) ?? true;
  static Future<void> setVibrationEnabled(bool value) async => await _prefs?.setBool(_keyVibrationEnabled, value);
  // Alias for legacy support
  static Future<void> saveVibrationEnabled(bool value) => setVibrationEnabled(value);

  static Future<bool> getHasSeenTutorial() async {
     return _prefs?.getBool(_keyHasSeenTutorial) ?? false;
  }
  
  static Future<void> setHasSeenTutorial(bool value) async => await _prefs?.setBool(_keyHasSeenTutorial, value);

  static Future<void> saveQuestionTime(int seconds) async {
    await _prefs?.setInt('question_time', seconds);
  }

  static int getQuestionTime() {
    return _prefs?.getInt('question_time') ?? 20;
  }

  // Progress
  static Future<void> saveTotalScore(int score) async {
    await _prefs?.setInt('total_score', score);
  }

  static int getTotalScore() {
    return _prefs?.getInt('total_score') ?? 0;
  }

  static Future<void> saveHighScore(int score) async {
    final currentHigh = getHighScore();
    if (score > currentHigh) {
      await _prefs?.setInt('high_score', score);
    }
  }

  static int getHighScore() {
    return _prefs?.getInt('high_score') ?? 0;
  }

  // Category Progress
  static Future<void> saveCategoryProgress(
    String categoryId,
    int unlockedLevels,
  ) async {
    await _prefs?.setInt('category_${categoryId}_unlocked', unlockedLevels);
  }

  static int getCategoryProgress(String categoryId) {
    return _prefs?.getInt('category_${categoryId}_unlocked') ?? 1;
  }

  // Level Progress
  static Future<void> saveLevelProgress(
    String categoryId,
    int levelNumber,
    int stars,
    int score,
  ) async {
    // Only update stars if new value is higher
    final currentStars = getLevelStars(categoryId, levelNumber);
    if (stars > currentStars) {
      await _prefs?.setInt('level_${categoryId}_${levelNumber}_stars', stars);
    }
    
    // Always save latest score (or high score? usually high score implies best)
    // The GameController handles high_score (global). This is level score.
    // Let's save max level score too.
    final currentLevelScore = getLevelScore(categoryId, levelNumber);
    if (score > currentLevelScore) {
      await _prefs?.setInt('level_${categoryId}_${levelNumber}_score', score);
    }

    if (stars > 0) {
      await _prefs?.setBool('level_${categoryId}_${levelNumber}_completed', true);
    }
  }

  static int getLevelStars(String categoryId, int levelNumber) {
    return _prefs?.getInt('level_${categoryId}_${levelNumber}_stars') ?? 0;
  }

  static int getLevelScore(String categoryId, int levelNumber) {
    return _prefs?.getInt('level_${categoryId}_${levelNumber}_score') ?? 0;
  }

  static bool isLevelCompleted(String categoryId, int levelNumber) {
    return _prefs?.getBool('level_${categoryId}_${levelNumber}_completed') ??
        false;
  }

  static bool isLevelUnlocked(String categoryId, int levelNumber) {
    if (levelNumber == 1) return true;
    return isLevelCompleted(categoryId, levelNumber - 1);
  }

  // Questions (for custom questions)
  static Future<void> saveQuestions(List<Question> questions) async {
    final jsonList = questions.map((q) => q.toJson()).toList();
    await _prefs?.setString('custom_questions', jsonEncode(jsonList));
  }

  static List<Question> loadQuestions() {
    final jsonString = _prefs?.getString('custom_questions');
    if (jsonString == null) return [];
    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.map((json) => Question.fromJson(json)).toList();
  }

  // Reset
  static Future<void> resetAllProgress() async {
    await _prefs?.clear();
  }

  static Future<void> resetCategoryProgress(String categoryId) async {
    final keys =
        _prefs?.getKeys().where((key) => key.contains(categoryId)) ?? [];
    for (final key in keys) {
      await _prefs?.remove(key);
    }
  }

  // Onboarding
  static Future<void> saveOnboardingSeen() async {
    await _prefs?.setBool('onboarding_seen', true);
  }

  static bool isOnboardingSeen() {
    return _prefs?.getBool('onboarding_seen') ?? false;
  }
  
  // ============ PROFILE MANAGEMENT ============
  
  /// Save all profiles as JSON string
  static Future<void> saveProfilesJson(String json) async {
    final prefs = await _instance;
    await prefs.setString('player_profiles', json);
  }
  
  /// Get profiles JSON string
  static String? getProfilesJson() {
    return _prefs?.getString('player_profiles');
  }
  
  /// Set active profile ID
  static Future<void> setActiveProfileId(String profileId) async {
    final prefs = await _instance;
    await prefs.setString('active_profile_id', profileId);
  }
  
  /// Get active profile ID
  static String? getActiveProfileId() {
    return _prefs?.getString('active_profile_id');
  }
  
  /// Check if profile setup is complete
  static bool isProfileSetupComplete() {
    return _prefs?.getBool('profile_setup_complete') ?? false;
  }
  
  /// Mark profile setup as complete
  static Future<void> setProfileSetupComplete(bool complete) async {
    final prefs = await _instance;
    await prefs.setBool('profile_setup_complete', complete);
  }

  // ============ NOTIFICATIONS ============

  static const String _keyDailyNotificationsScheduled =
      'daily_notifications_scheduled_v6';
  static const String _keyDailyNotificationsEnabled =
      'daily_notifications_enabled';
  static const String _keyNotificationsTzOffsetMin =
      'daily_notifications_tz_offset_min';
  static const String _keyNotificationsRefreshDay =
      'daily_notifications_refresh_day';
  static const String _keyNotifiedAnnouncementIds =
      'notified_announcement_ids';

  static bool areDailyNotificationsScheduled() {
    return _prefs?.getBool(_keyDailyNotificationsScheduled) ?? false;
  }

  static Future<void> setDailyNotificationsScheduled(bool scheduled) async {
    final prefs = await _instance;
    await prefs.setBool(_keyDailyNotificationsScheduled, scheduled);
  }

  static int? getNotificationsTzOffsetMinutes() {
    return _prefs?.getInt(_keyNotificationsTzOffsetMin);
  }

  static Future<void> setNotificationsTzOffsetMinutes(int minutes) async {
    final prefs = await _instance;
    await prefs.setInt(_keyNotificationsTzOffsetMin, minutes);
  }

  static String? getNotificationsRefreshDay() {
    return _prefs?.getString(_keyNotificationsRefreshDay);
  }

  static Future<void> setNotificationsRefreshDay(String dayKey) async {
    final prefs = await _instance;
    await prefs.setString(_keyNotificationsRefreshDay, dayKey);
  }

  static Set<String> getNotifiedAnnouncementIds() {
    return (_prefs?.getStringList(_keyNotifiedAnnouncementIds) ??
            const <String>[])
        .toSet();
  }

  static Future<void> markAnnouncementNotified(String announcementId) async {
    final clean = announcementId.trim();
    if (clean.isEmpty) return;
    final prefs = await _instance;
    final current = getNotifiedAnnouncementIds()..add(clean);
    final list = current.toList();
    final bounded = list.length > 100 ? list.sublist(list.length - 100) : list;
    await prefs.setStringList(_keyNotifiedAnnouncementIds, bounded);
  }

  static bool getDailyNotificationsEnabled() {
    return _prefs?.getBool(_keyDailyNotificationsEnabled) ?? true;
  }

  static Future<void> setDailyNotificationsEnabled(bool enabled) async {
    final prefs = await _instance;
    await prefs.setBool(_keyDailyNotificationsEnabled, enabled);
  }

  // ============ APP CONTROL & PLAYER CODE CACHE ============

  static const String _keyDevicePlayerCode = 'device_player_code';
  static const String _keyCachedConfigVersion = 'cached_config_version';
  static const String _keyCachedAppControlJson = 'cached_app_control_json';
  static const String _keyLastAppControlSyncMs = 'last_app_control_sync_ms';
  static const String _keySeenAnnouncementIds = 'seen_announcement_ids';
  static const String _keyOptionalUpdateLastPromptMs =
      'optional_update_last_prompt_ms';
  static const String _keyPlayUpdateLastProbeMs =
      'play_update_last_probe_ms';
  static const String _keyLastDirectorySyncMs = 'last_directory_sync_ms';
  static const String _keyCachedCmsVersion = 'cached_cms_version';
  static const String _keyCachedCmsBundleJson = 'cached_cms_bundle_json';
  static const String _keyCachedEthicsVersion = 'cached_ethics_version';
  static const String _keyCachedEthicsDictJson = 'cached_ethics_dict_json';

  static String? getDevicePlayerCode() {
    final code = _prefs?.getString(_keyDevicePlayerCode);
    return PlayerProfile.isValidPlayerCode(code) ? code!.trim().toUpperCase() : null;
  }

  static Future<void> setDevicePlayerCode(String code) async {
    final normalized = code.trim().toUpperCase();
    if (!PlayerProfile.isValidPlayerCode(normalized)) return;
    final prefs = await _instance;
    await prefs.setString(_keyDevicePlayerCode, normalized);
  }

  static Future<String> getOrCreateDevicePlayerCode() async {
    final existing = getDevicePlayerCode();
    if (existing != null) return existing;
    final created = PlayerProfile.generatePlayerCode();
    await setDevicePlayerCode(created);
    return created;
  }

  static int getCachedConfigVersion() {
    return _prefs?.getInt(_keyCachedConfigVersion) ?? 0;
  }

  static Future<void> setCachedConfigVersion(int version) async {
    final prefs = await _instance;
    await prefs.setInt(_keyCachedConfigVersion, version);
  }

  static String? getCachedAppControlJson() {
    return _prefs?.getString(_keyCachedAppControlJson);
  }

  static Future<void> setCachedAppControlJson(String json) async {
    final prefs = await _instance;
    await prefs.setString(_keyCachedAppControlJson, json);
  }

  static int getLastAppControlSyncMs() {
    return _prefs?.getInt(_keyLastAppControlSyncMs) ?? 0;
  }

  static Future<void> setLastAppControlSyncMs(int ms) async {
    final prefs = await _instance;
    await prefs.setInt(_keyLastAppControlSyncMs, ms);
  }

  static Set<String> getSeenAnnouncementIds() {
    return (_prefs?.getStringList(_keySeenAnnouncementIds) ?? const <String>[])
        .toSet();
  }

  static Future<void> markAnnouncementSeen(String announcementId) async {
    final clean = announcementId.trim();
    if (clean.isEmpty) return;
    final prefs = await _instance;
    final current = getSeenAnnouncementIds()..add(clean);
    // Bound stored IDs cleanly to prevent unbounded SharedPreferences growth.
    final list = current.toList();
    final bounded = list.length > 100 ? list.sublist(list.length - 100) : list;
    await prefs.setStringList(_keySeenAnnouncementIds, bounded);
  }

  static int getOptionalUpdateLastPromptMs() {
    return _prefs?.getInt(_keyOptionalUpdateLastPromptMs) ?? 0;
  }

  static Future<void> setOptionalUpdateLastPromptMs(int ms) async {
    final prefs = await _instance;
    await prefs.setInt(_keyOptionalUpdateLastPromptMs, ms);
  }

  static int getPlayUpdateLastProbeMs() {
    return _prefs?.getInt(_keyPlayUpdateLastProbeMs) ?? 0;
  }

  static Future<void> setPlayUpdateLastProbeMs(int ms) async {
    final prefs = await _instance;
    await prefs.setInt(_keyPlayUpdateLastProbeMs, ms);
  }

  static int getLastDirectorySyncMs() {
    return _prefs?.getInt(_keyLastDirectorySyncMs) ?? 0;
  }

  static Future<void> setLastDirectorySyncMs(int ms) async {
    final prefs = await _instance;
    await prefs.setInt(_keyLastDirectorySyncMs, ms);
  }

  static int getCachedCmsVersion() {
    return _prefs?.getInt(_keyCachedCmsVersion) ?? 0;
  }

  static Future<void> setCachedCmsVersion(int version) async {
    final prefs = await _instance;
    await prefs.setInt(_keyCachedCmsVersion, version);
  }

  static String? getCachedCmsBundleJson() {
    return _prefs?.getString(_keyCachedCmsBundleJson);
  }

  static Future<void> setCachedCmsBundleJson(String json) async {
    final prefs = await _instance;
    await prefs.setString(_keyCachedCmsBundleJson, json);
  }

  static int getCachedEthicsVersion() {
    return _prefs?.getInt(_keyCachedEthicsVersion) ?? 0;
  }

  static Future<void> setCachedEthicsVersion(int version) async {
    final prefs = await _instance;
    await prefs.setInt(_keyCachedEthicsVersion, version);
  }

  static String? getCachedEthicsDictJson() {
    return _prefs?.getString(_keyCachedEthicsDictJson);
  }

  static Future<void> setCachedEthicsDictJson(String json) async {
    final prefs = await _instance;
    await prefs.setString(_keyCachedEthicsDictJson, json);
  }

  static String? getCachedInboxJson() {
    return _prefs?.getString(_keyCachedInboxJson);
  }

  static Future<void> setCachedInboxJson(String json) async {
    final prefs = await _instance;
    await prefs.setString(_keyCachedInboxJson, json);
  }

  static bool getWiseTeacherEnabled() =>
      _prefs?.getBool(_keyWiseTeacherEnabled) ?? true;

  static Future<void> setWiseTeacherEnabled(bool value) async {
    final prefs = await _instance;
    await prefs.setBool(_keyWiseTeacherEnabled, value);
  }

  // ============ GZIP QUESTION PACKS & ROTATING POOL (PLAN 20) ============

  static int getCategoryPackVersion(String categoryId) {
    final clean = categoryId.trim();
    if (clean.isEmpty) return 0;
    return _prefs?.getInt('category_pack_version_$clean') ?? 0;
  }

  static Future<void> setCategoryPackVersion(
    String categoryId,
    int version,
  ) async {
    final clean = categoryId.trim();
    if (clean.isEmpty) return;
    final prefs = await _instance;
    await prefs.setInt('category_pack_version_$clean', version);
  }

  static Set<String> getRotatingPoolSeenIds(
    String categoryId,
    int levelNumber,
  ) {
    final clean = categoryId.trim();
    if (clean.isEmpty) return <String>{};
    return (_prefs?.getStringList('rotating_pool_seen_${clean}_$levelNumber') ??
            const <String>[])
        .toSet();
  }

  static Future<void> setRotatingPoolSeenIds(
    String categoryId,
    int levelNumber,
    Set<String> ids,
  ) async {
    final clean = categoryId.trim();
    if (clean.isEmpty) return;
    final prefs = await _instance;
    await prefs.setStringList(
      'rotating_pool_seen_${clean}_$levelNumber',
      ids.where((e) => e.trim().isNotEmpty).toList(),
    );
  }

  // ============ PLAN 12: DAILY WIDGET CACHE & LOCAL VIRAL STATS ============

  static const String _keyWidgetQuoteTitle = 'cached_daily_quote_title';
  static const String _keyWidgetQuoteText = 'cached_daily_quote_text';
  static const String _keyWidgetQuoteAuthor = 'cached_daily_quote_author';
  static const String _keyWidgetQuoteRef = 'cached_daily_quote_ref';
  static const String _keyWidgetQuotesPool = 'cached_daily_quotes_pool';
  static const String _keyViralShareCounts = 'viral_share_counts_json';

  static Future<void> saveCachedDailyWidgetQuote({
    required String title,
    required String text,
    required String author,
    String reference = '',
    String? poolJson,
  }) async {
    final prefs = await _instance;
    await prefs.setString(_keyWidgetQuoteTitle, title.trim());
    await prefs.setString(_keyWidgetQuoteText, text.trim());
    await prefs.setString(_keyWidgetQuoteAuthor, author.trim());
    await prefs.setString(_keyWidgetQuoteRef, reference.trim());
    if (poolJson != null && poolJson.isNotEmpty) {
      await prefs.setString(_keyWidgetQuotesPool, poolJson);
    }
  }

  static String? getCachedDailyWidgetQuoteText() =>
      _prefs?.getString(_keyWidgetQuoteText);

  static String? getCachedDailyWidgetQuoteAuthor() =>
      _prefs?.getString(_keyWidgetQuoteAuthor);

  static Map<String, int> getViralShareCounts() {
    final raw = _prefs?.getString(_keyViralShareCounts);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final e in decoded.entries)
          if (e.value is num) e.key.toString(): (e.value as num).toInt(),
      };
    } catch (_) {
      return const {};
    }
  }

  static Future<int> incrementViralShareCount(String kindKey) async {
    final prefs = await _instance;
    final current = Map<String, int>.from(getViralShareCounts());
    final next = (current[kindKey] ?? 0) + 1;
    current[kindKey] = next;
    await prefs.setString(_keyViralShareCounts, jsonEncode(current));
    return next;
  }

  // ============ FLOATING ZIKR CAPSULE & DAILY/WEEKLY HABIT ENGINE ============

  static const String _keyFloatingZikrEnabled = 'floating_zikr_enabled';
  static const String _keyFloatingZikrInterval = 'floating_zikr_interval_minutes';
  static const String _keyFloatingZikrPool = 'floating_zikr_pool_json';
  static const String _keyInAppZikrEnabled = 'in_app_zikr_capsule_enabled';
  static const String _keyDailyHabitState = 'daily_habit_state_json_v1';

  static bool getFloatingZikrEnabled() =>
      _prefs?.getBool(_keyFloatingZikrEnabled) ?? false;

  static Future<void> setFloatingZikrEnabled(bool enabled) async {
    final prefs = await _instance;
    await prefs.setBool(_keyFloatingZikrEnabled, enabled);
  }

  static int getFloatingZikrIntervalMinutes() =>
      (_prefs?.getInt(_keyFloatingZikrInterval) ?? 60).clamp(15, 360);

  static Future<void> setFloatingZikrIntervalMinutes(int minutes) async {
    final prefs = await _instance;
    await prefs.setInt(_keyFloatingZikrInterval, minutes.clamp(15, 360));
  }

  static Future<void> saveFloatingZikrPoolJson(String json) async {
    final prefs = await _instance;
    await prefs.setString(_keyFloatingZikrPool, json);
  }

  static String? getFloatingZikrPoolJson() =>
      _prefs?.getString(_keyFloatingZikrPool);

  static bool getInAppZikrCapsuleEnabled() =>
      _prefs?.getBool(_keyInAppZikrEnabled) ?? true;

  static Future<void> setInAppZikrCapsuleEnabled(bool enabled) async {
    final prefs = await _instance;
    await prefs.setBool(_keyInAppZikrEnabled, enabled);
  }

  static String? getDailyHabitStateJson() =>
      _prefs?.getString(_keyDailyHabitState);

  static Future<void> saveDailyHabitStateJson(String json) async {
    final prefs = await _instance;
    await prefs.setString(_keyDailyHabitState, json);
  }

  static Future<SharedPreferences?> getRawPrefs() async => _instance;
}