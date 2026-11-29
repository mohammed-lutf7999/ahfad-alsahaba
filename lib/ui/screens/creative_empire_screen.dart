import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/app_theme.dart';
import '../../core/size_config.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/local/empire_data.dart';
import 'empire/empire_backgrounds.dart';
import 'empire/empire_identity_and_team.dart';
import 'empire/empire_pavilion_section.dart';

class CreativeEmpireScreen extends StatefulWidget {
  const CreativeEmpireScreen({super.key});

  @override
  State<CreativeEmpireScreen> createState() => _CreativeEmpireScreenState();
}

class _CreativeEmpireScreenState extends State<CreativeEmpireScreen>
    with TickerProviderStateMixin {
  late ScrollController _scrollController;
  late AnimationController _entranceController;
  bool _isDarkMode = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    setState(() => _isDarkMode = !_isDarkMode);
  }

  Color _backgroundColor(AppCustomTheme theme) =>
      _isDarkMode ? theme.deepBackground : const Color(0xFFF5F5F5);
  Color get _textColor => _isDarkMode ? Colors.white : Colors.black87;
  Color _accentColor(AppCustomTheme theme) => theme.sovereignAccent;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = _accentColor(customTheme);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _isDarkMode
          ? AppTheme.royalOverlayStyle
          : AppTheme.lightSurfaceOverlayStyle,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: _backgroundColor(customTheme),
          floatingActionButton: FloatingActionButton(
            onPressed: _toggleTheme,
            backgroundColor: accent,
            child: Icon(
              _isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: customTheme.onAccent,
            ),
          ),
          body: Stack(
            children: [
              if (_isDarkMode)
                const EmpireLegendaryBackground()
              else
                const EmpireLightBackground(),
              SafeArea(
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: EmpireImperialBackButton(
                            onTap: () => Navigator.pop(context),
                            isDark: _isDarkMode,
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: FadeTransition(
                          opacity: _entranceController,
                          child: Column(
                            children: [
                              Icon(
                                Icons.verified_user_rounded,
                                color: accent,
                                size: 40,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'الإمبراطورية الإبداعية',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: accent,
                                  shadows: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.5),
                                      blurRadius: 20,
                                      spreadRadius: 5,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'Legacy of Excellence',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 14,
                                  letterSpacing: 3,
                                  color: _textColor.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: EmpireDesignerIdentityCard(isDark: _isDarkMode),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: getProportionateScreenHeight(40)),
                    ),
                    _buildSectionTitle('صرح الإنجازات', accent),
                    SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => EmpirePavilionSection(
                            section: EmpireData.sections[index],
                            isDark: _isDarkMode,
                          ),
                          childCount: EmpireData.sections.length,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: getProportionateScreenHeight(40)),
                    ),
                    _buildSectionTitle('فريق الإمبراطورية', accent),
                    SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          EmpireTeamMemberTile(
                            name: 'م. محمد أكرم لطف',
                            role: 'القائد التقني والمصمم',
                            details:
                                'مهندس البرمجيات المسؤول عن تخطيط وتطوير النظام بالكامل، وتصميم تجربة المستخدم، وضمان جودة الأداء.',
                            imagePath: 'assets/images/logo.png',
                            isDark: _isDarkMode,
                          ),
                          const SizedBox(height: 16),
                          EmpireTeamMemberTile(
                            name: 'م. فهمي القعاري',
                            role: 'مهندس الصوت والإبداع',
                            details:
                                'المسؤول عن الإنتاج الصوتي، التعليق الصوتي، وإضافة اللمسات الفنية السمعية التي تضفي روحاً على التطبيق.',
                            icon: Icons.mic_rounded,
                            isDark: _isDarkMode,
                          ),
                        ]),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: getProportionateScreenHeight(40)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color accent) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: accent, width: 4)),
            ),
            child: Text(
              title,
              style: TextStyle(
                color: _isDarkMode ? accent : Colors.black87,
                fontFamily: 'Cairo',
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
