import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/services/admin_service.dart';
import '../widgets/admin_ui_kit.dart';

/// Dynamic Ethics Encyclopedia manager & live sentence tester tab in Mobile Admin.
class EthicsDictionaryTab extends StatefulWidget {
  const EthicsDictionaryTab({super.key});

  @override
  State<EthicsDictionaryTab> createState() => _EthicsDictionaryTabState();
}

class _EthicsDictionaryTabState extends State<EthicsDictionaryTab> {
  final _testCtrl = TextEditingController();
  final _wordCtrl = TextEditingController();
  final _whiteCtrl = TextEditingController();
  String _matchMode = 'exact_word';
  String _dialect = 'general';

  bool _loading = true;
  int _version = 1;
  List<Map<String, dynamic>> _banned = const [];
  List<Map<String, dynamic>> _whitelist = const [];
  Map<String, dynamic>? _testResult;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _testCtrl.dispose();
    _wordCtrl.dispose();
    _whiteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final data = await AdminService().listEthicsDictionary();
      if (!mounted) return;
      _hydrate(data);
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'تعذر تحميل القاموس: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _hydrate(Map<String, dynamic>? data) {
    if (data == null) return;
    _version = (data['ethics_version'] as num?)?.toInt() ?? 1;
    final bRaw = data['banned_words'];
    final wRaw = data['whitelist_words'];
    _banned = bRaw is List
        ? bRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const [];
    _whitelist = wRaw is List
        ? wRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const [];
  }

  Future<void> _runTest() async {
    final txt = _testCtrl.text.trim();
    if (txt.isEmpty) return;
    try {
      final res = await AdminService().testEthicsText(txt);
      if (mounted) setState(() => _testResult = res);
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'فشل المختبر: $e', isError: true);
    }
  }

  Future<void> _manage({
    required String target,
    required String action,
    String word = '',
    int? id,
  }) async {
    try {
      final res = await AdminService().manageEthicsWord(
        target: target,
        action: action,
        word: word,
        matchMode: _matchMode,
        dialectTag: _dialect,
        id: id,
      );
      if (!mounted) return;
      setState(() => _hydrate(res));
      showAdminFeedback(context, 'تم تحديث موسوعة الأخلاق ✅');
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'فشل التحديث: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    if (_loading) return Center(child: CircularProgressIndicator(color: accent));

    return RefreshIndicator(
      onRefresh: _load,
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          AdminSectionCard(
            title: '🧪 مختبر الجمل الحي (إصدار #$_version)',
            icon: Icons.science_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminTextField(
                  controller: _testCtrl,
                  label: 'اكتب جملة لاختبارها على المحرك السحابي...',
                ),
                const SizedBox(height: 8),
                AdminPrimaryButton(
                  key: const Key('btn_ethics_test_mobile'),
                  label: 'فحص الجملة الآن',
                  icon: Icons.verified_user_rounded,
                  onPressed: _runTest,
                ),
                if (_testResult != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_testResult!['blocked'] == true
                              ? Colors.redAccent
                              : const Color(0xFF10B981))
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_testResult!['blocked'] == true ? '🚫 محظور' : '✅ سليم ومسموح'} • ${_testResult!['reason'] ?? ''}\nالمُطبّع: ${_testResult!['normalized'] ?? ''}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          AdminSectionCard(
            title: '🚫 إضافة كلمة محظورة',
            icon: Icons.block_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminTextField(controller: _wordCtrl, label: 'الكلمة أو النمط'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _matchMode,
                        dropdownColor: AppCustomTheme.of(context).surfaceCard,
                        items: const [
                          DropdownMenuItem(value: 'exact_word', child: Text('كلمة مطابقة', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                          DropdownMenuItem(value: 'root_substring', child: Text('جذر كلمة', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                          DropdownMenuItem(value: 'regex_guard', child: Text('Regex', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                        ],
                        onChanged: (v) => setState(() => _matchMode = v ?? 'exact_word'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _dialect,
                        dropdownColor: AppCustomTheme.of(context).surfaceCard,
                        items: const [
                          DropdownMenuItem(value: 'general', child: Text('عام', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                          DropdownMenuItem(value: 'yemen', child: Text('يمني', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                          DropdownMenuItem(value: 'gulf', child: Text('خليجي', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                          DropdownMenuItem(value: 'egypt', child: Text('مصري', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                          DropdownMenuItem(value: 'english', child: Text('إنجليزي', style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12))),
                        ],
                        onChanged: (v) => setState(() => _dialect = v ?? 'general'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AdminPrimaryButton(
                  label: 'إضافة وتحديث الأجهزة',
                  icon: Icons.add_rounded,
                  onPressed: () async {
                    if (_wordCtrl.text.trim().length < 2) return;
                    await _manage(target: 'banned', action: 'add', word: _wordCtrl.text);
                    _wordCtrl.clear();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AdminSectionCard(
            title: '✅ استثناء كلمة سليمة (${_whitelist.length})',
            icon: Icons.check_circle_outline_rounded,
            accentColor: const Color(0xFF10B981),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AdminTextField(
                        controller: _whiteCtrl,
                        label: 'كلمة مستثناة (مثل: اكسب)',
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () async {
                        if (_whiteCtrl.text.trim().length < 2) return;
                        await _manage(target: 'whitelist', action: 'add', word: _whiteCtrl.text);
                        _whiteCtrl.clear();
                      },
                      icon: Icon(Icons.add_circle_rounded, color: accent),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _whitelist.map((w) {
                    return Chip(
                      backgroundColor: Colors.white10,
                      label: Text(
                        (w['word'] ?? '').toString(),
                        style: const TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 11.5),
                      ),
                      deleteIcon: const Icon(Icons.close, size: 14, color: Colors.redAccent),
                      onDeleted: () => _manage(
                        target: 'whitelist',
                        action: 'delete',
                        id: (w['id'] as num?)?.toInt(),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AdminSectionCard(
            title: '🛡️ الكلمات المحظورة (${_banned.length})',
            icon: Icons.shield_rounded,
            child: Column(
              children: _banned.take(40).map((w) {
                final active = w['is_active'] == true;
                final id = (w['id'] as num?)?.toInt();
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    (w['word'] ?? '').toString(),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: active ? Colors.white : Colors.white54,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${w['match_mode']} • ${w['dialect_tag']}',
                    style: const TextStyle(fontFamily: 'Cairo', color: Colors.white60, fontSize: 11),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          active ? Icons.pause_circle_outline : Icons.play_circle_outline,
                          color: accent,
                          size: 20,
                        ),
                        onPressed: () => _manage(target: 'banned', action: 'toggle', id: id),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                        onPressed: () => _manage(target: 'banned', action: 'delete', id: id),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
