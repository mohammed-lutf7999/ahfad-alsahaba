import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/services/challenge_game_service.dart';
import '../../../data/services/nearby_service.dart' as nearby;
import 'waiting_room_screen.dart';
import 'widgets/nearby_challenge_card.dart';

/// شاشة البحث والانضمام لتحدي
class JoinChallengeScreen extends StatefulWidget {
  const JoinChallengeScreen({super.key});

  @override
  State<JoinChallengeScreen> createState() => _JoinChallengeScreenState();
}

class _JoinChallengeScreenState extends State<JoinChallengeScreen>
    with TickerProviderStateMixin {
  late AnimationController _searchController;
  Timer? _connectTimeoutTimer;
  bool _isSearching = false;
  bool _isConnecting = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _searchController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();
    nearby.NearbyService.instance.addListener(_onNearbyStateChanged);
    _startSearch();
  }

  @override
  void dispose() {
    _connectTimeoutTimer?.cancel();
    _searchController.dispose();
    nearby.NearbyService.instance.removeListener(_onNearbyStateChanged);
    super.dispose();
  }

  void _onNearbyStateChanged() {
    if (!mounted || _hasNavigated) return;
    final connectionState = nearby.NearbyService.instance.connectionState;
    debugPrint('🔄 Nearby state changed: $connectionState');

    if (connectionState == nearby.ConnectionState.connected) {
      _connectTimeoutTimer?.cancel();
      _connectTimeoutTimer = null;
      _hasNavigated = true;
      debugPrint('✅ Connected! Navigating to waiting room...');
      _navigateToWaitingRoom();
      return;
    }

    if (_isConnecting &&
        connectionState == nearby.ConnectionState.disconnected) {
      _connectTimeoutTimer?.cancel();
      _connectTimeoutTimer = null;
      setState(() => _isConnecting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر إتمام الاتصال بالتحدي، حاول مرة أخرى'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {});
  }

  Future<void> _startSearch() async {
    setState(() => _isSearching = true);
    await ChallengeGameService.instance.initAsClient();
    if (mounted) setState(() => _isSearching = false);
  }

  void _navigateToWaitingRoom() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const WaitingRoomScreen()),
    );
  }

  Future<void> _joinChallenge(nearby.DiscoveredChallenge challenge) async {
    if (_isConnecting || _hasNavigated) return;
    setState(() => _isConnecting = true);
    SoundService().playClick();
    debugPrint('🔗 Attempting to join challenge: ${challenge.hostName}');

    final success = await nearby.NearbyService.instance.requestConnection(
      endpointId: challenge.endpointId,
      playerName: ChallengeGameService.instance.localPlayer?.name ?? 'Player',
    );
    debugPrint('🔗 Connection request result: $success');

    if (!mounted || _hasNavigated) return;

    if (nearby.NearbyService.instance.connectionState ==
        nearby.ConnectionState.connected) {
      _connectTimeoutTimer?.cancel();
      _hasNavigated = true;
      _navigateToWaitingRoom();
      return;
    }

    if (success) {
      _connectTimeoutTimer?.cancel();
      _connectTimeoutTimer = Timer(const Duration(seconds: 15), () {
        if (!mounted || _hasNavigated) return;
        if (nearby.NearbyService.instance.connectionState ==
            nearby.ConnectionState.connected) {
          _hasNavigated = true;
          _navigateToWaitingRoom();
        } else {
          setState(() => _isConnecting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('انتهت مهلة الاتصال، تأكد من قرب الجهازين وحاول مجدداً'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      });
    } else {
      setState(() => _isConnecting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('فشل الاتصال، حاول مرة أخرى'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final discoveredChallenges =
        nearby.NearbyService.instance.discoveredChallenges;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        nearby.NearbyService.instance.stopAll();
      },
      child: Scaffold(
        backgroundColor: customTheme.deepBackground,
        body: Container(
          decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(customTheme),
                NearbySearchIndicator(
                  searchController: _searchController,
                  isSearching: _isSearching,
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: discoveredChallenges.isEmpty
                      ? _buildEmptyState()
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: discoveredChallenges.length,
                          itemBuilder: (context, index) {
                            final challenge = discoveredChallenges[index];
                            return NearbyChallengeCard(
                              challenge: challenge,
                              isConnecting: _isConnecting,
                              onJoin: () => _joinChallenge(challenge),
                            );
                          },
                        ),
                ),
                _buildRefreshButton(customTheme),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppCustomTheme customTheme) {
    final accent = customTheme.sovereignAccent;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: customTheme.buttonGradient,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withAlpha(80),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.search_rounded,
                    color: customTheme.onAccent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: ShaderMask(
                      shaderCallback: (bounds) => LinearGradient(
                        colors: [customTheme.secondaryAccent, accent],
                      ).createShader(bounds),
                      child: const Text(
                        'البحث عن تحدي',
                        maxLines: 1,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () async {
              SoundService().playClick();
              await nearby.NearbyService.instance.stopAll();
              if (!mounted) return;
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withAlpha(40),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withAlpha(80)),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: accent,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_tethering_off_rounded,
            size: 60,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            'لا توجد تحديات قريبة',
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'تأكد من تفعيل البلوتوث والموقع',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRefreshButton(AppCustomTheme customTheme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: _isSearching ? null : _startSearch,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: customTheme.surfaceCard.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: customTheme.borderAccent),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.refresh_rounded,
                color: customTheme.sovereignAccent
                    .withValues(alpha: _isSearching ? 0.35 : 0.9),
              ),
              const SizedBox(width: 8),
              Text(
                'إعادة البحث',
                style: TextStyle(
                  color: customTheme.textLight
                      .withValues(alpha: _isSearching ? 0.35 : 0.9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
