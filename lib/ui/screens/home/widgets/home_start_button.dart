import 'package:flutter/material.dart';
import '../../../../core/app_theme.dart';
import '../../../../core/size_config.dart';
import '../../../../core/sound_service.dart';

/// زر «ابدأ التحدي» الرئيسي وزر «خريطة الفتوحات» التفاعلي بصف واحد متوازن
class HomeStartButton extends StatefulWidget {
  final VoidCallback onTap;
  final VoidCallback? onConquestMapTap;

  const HomeStartButton({
    super.key,
    required this.onTap,
    this.onConquestMapTap,
  });

  @override
  State<HomeStartButton> createState() => _HomeStartButtonState();
}

class _HomeStartButtonState extends State<HomeStartButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: false);
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final startButton = _buildPrimaryChallengeButton(
      compact: widget.onConquestMapTap != null,
    );

    if (widget.onConquestMapTap == null) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: startButton,
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(flex: 11, child: startButton),
          const SizedBox(width: 10),
          Expanded(
            flex: 10,
            child: _buildConquestMapButton(widget.onConquestMapTap!),
          ),
        ],
      ),
    );
  }

  Widget _buildConquestMapButton(VoidCallback onTap) {
    return GestureDetector(
      key: const ValueKey('home_conquest_map_btn'),
      onTap: () {
        SoundService().playClick();
        onTap();
      },
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF14533C), Color(0xFF0A2E22)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.85),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.rtl,
          children: [
            Icon(
              Icons.map_rounded,
              color: Color(0xFFFFD700),
              size: 20,
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'خريطة الفتوحات',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFFFF8E1),
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryChallengeButton({required bool compact}) {
    return GestureDetector(
        onTap: () {
          SoundService().playClick();
          widget.onTap();
        },
        child: Stack(
          children: [
            // Base Layer with Gold Gradient & Shadow
            Container(
              decoration: BoxDecoration(
                gradient: AppTheme.goldGradient,
                borderRadius: BorderRadius.circular(compact ? 18 : 20),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentColor.withValues(alpha: 0.5),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: const Color(0xFFFFD700).withValues(alpha: 0.3),
                    blurRadius: 10,
                    spreadRadius: -2,
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    textDirection: TextDirection.rtl,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.white24,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: AppTheme.primaryDark,
                          size: compact ? 22 : getProportionateScreenWidth(28),
                        ),
                      ),
                      SizedBox(width: compact ? 6 : getProportionateScreenWidth(14)),
                      Flexible(
                        child: Text(
                          'ابدأ التحدي',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 15.5 : getProportionateScreenWidth(22),
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryDark,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Shimmer Effect
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(compact ? 18 : 20),
                child: AnimatedBuilder(
                  animation: _shimmerController,
                  builder: (context, child) {
                    return FractionallySizedBox(
                      widthFactor: 0.6,
                      heightFactor: 1.0,
                      alignment: AlignmentTween(
                        begin: const Alignment(-3.5, 0.0),
                        end: const Alignment(3.5, 0.0),
                      ).evaluate(_shimmerController),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.8),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.5, 1.0],
                            begin: const Alignment(-0.5, -0.5),
                            end: const Alignment(1.5, 1.5),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Glass/Gloss Highlight (Top edge)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 25,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(compact ? 18 : 20),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.4),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
  }
}
