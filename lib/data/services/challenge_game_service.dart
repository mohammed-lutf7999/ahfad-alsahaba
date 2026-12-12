import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/challenge_config.dart';
import '../models/challenge_message.dart';
import '../models/multiplayer_player.dart';
import '../models/question_model.dart';
import '../services/question_service.dart';
import 'nearby_service.dart';
import 'profile_service.dart';
import '../../core/sound_service.dart';

/// خدمة إدارة لعبة التحدي بدون اتصال (Nearby Connections: بلوتوث + Wi-Fi Direct)
class ChallengeGameService extends ChangeNotifier {
  static ChallengeGameService? _instance;
  static ChallengeGameService get instance {
    _instance ??= ChallengeGameService._();
    return _instance!;
  }

  ChallengeGameService._({NearbyService? nearbyService})
      : _nearbyService = nearbyService ?? NearbyService.instance;

  /// مصنع معزول لاختبارات محاكاة تعدد الأجهزة (Host + Clients) عبر بروتوكول JSON الحقيقي.
  @visibleForTesting
  factory ChallengeGameService.createForTesting() => ChallengeGameService._();

  static const List<String> allOfflineCategories = [
    'quran',
    'hadith',
    'fiqh',
    'seerah',
    'history',
    'aqeedah',
  ];

  final NearbyService _nearbyService;

  // حالة اللعبة
  ChallengeState _state = ChallengeState.waiting;
  ChallengeState get state => _state;

  // إعدادات التحدي
  ChallengeConfig? _config;
  ChallengeConfig? get config => _config;

  // اللاعبون
  final List<MultiplayerPlayer> _players = [];
  List<MultiplayerPlayer> get players => List.unmodifiable(_players);

  // ربط معرّف نقطة Nearby بمعرّف اللاعب لمنع تجمد الغرفة عند انقطاع أي ضيف
  final Map<String, String> _endpointToPlayerId = {};

  // منع تكرار احتساب نفس السؤال لنفس اللاعب عند إعادة إرسال الحزم
  final Map<String, Set<int>> _answeredQuestionsByPlayer = {};

  // اللاعب المحلي
  MultiplayerPlayer? _localPlayer;
  MultiplayerPlayer? get localPlayer => _localPlayer;

  // الأسئلة
  List<Question> _questions = [];
  List<Question> get questions => _questions;

  // السؤال الحالي
  int _currentQuestionIndex = 0;
  int get currentQuestionIndex => _currentQuestionIndex;
  Question? get currentQuestion =>
      _currentQuestionIndex < _questions.length
          ? _questions[_currentQuestionIndex]
          : null;

  // أوقات التحدي
  DateTime? _gameStartTime;
  DateTime? _questionStartTime;

  // مؤقتات أمان (ملغاة صراحةً في _endGame وreset)
  Timer? _finishSafetyTimer;
  Timer? _remoteEndGraceTimer;

  // هل أجاب اللاعب المحلي
  bool _hasAnswered = false;
  bool get hasAnswered => _hasAnswered;

  // النتيجة النهائية
  ChallengeResult? _result;
  ChallengeResult? get result => _result;

  // هل المضيف
  bool _isHost = false;
  bool get isHost => _isHost;

  bool get hasPendingTimers =>
      (_finishSafetyTimer?.isActive ?? false) ||
      (_remoteEndGraceTimer?.isActive ?? false);

  @visibleForTesting
  Future<void> Function(ChallengeMessage message)? broadcastMessageOverride;

  @visibleForTesting
  Future<void> Function(String endpointId, ChallengeMessage message)?
      sendMessageOverride;

  @visibleForTesting
  Future<List<Question>> Function(ChallengeConfig config)?
      questionsLoaderOverride;

  @visibleForTesting
  Duration endGameGraceDuration = const Duration(milliseconds: 1200);

  @visibleForTesting
  Duration finishSafetyTimeout = const Duration(seconds: 30);

  @visibleForTesting
  bool enableAudioSideEffects = true;

  @visibleForTesting
  int Function()? questionElapsedMsOverride;

  /// تهيئة كمضيف
  Future<bool> initAsHost(
    ChallengeConfig config, {
    MultiplayerPlayer? hostPlayerOverride,
    bool skipNearbyStart = false,
  }) async {
    _cancelTimers();
    _isHost = true;
    _config = config;
    _state = ChallengeState.waiting;
    _result = null;
    _questions = [];
    _currentQuestionIndex = 0;
    _hasAnswered = false;
    _players.clear();
    _endpointToPlayerId.clear();
    _answeredQuestionsByPlayer.clear();

    final profile = ProfileService.instance.activeProfile;
    _localPlayer = hostPlayerOverride ??
        MultiplayerPlayer(
          id: config.challengeId,
          name: profile?.name ?? config.hostName,
          avatarIndex: profile?.avatarIndex ?? 0,
          isHost: true,
          isReady: true,
        );
    _players.add(_localPlayer!);

    _setupCallbacks();

    final started = skipNearbyStart
        ? true
        : await _nearbyService.startAdvertising(
            playerName: _localPlayer!.name,
            config: config,
          );

    notifyListeners();
    return started;
  }

  /// تهيئة كعميل
  Future<void> initAsClient({
    MultiplayerPlayer? clientPlayerOverride,
    bool skipNearbyStart = false,
  }) async {
    _cancelTimers();
    _isHost = false;
    _state = ChallengeState.waiting;
    _result = null;
    _questions = [];
    _currentQuestionIndex = 0;
    _hasAnswered = false;
    _players.clear();
    _endpointToPlayerId.clear();
    _answeredQuestionsByPlayer.clear();

    final profile = ProfileService.instance.activeProfile;
    _localPlayer = clientPlayerOverride ??
        MultiplayerPlayer(
          id: 'LOCAL_${DateTime.now().millisecondsSinceEpoch}',
          name: profile?.name ?? 'لاعب',
          avatarIndex: profile?.avatarIndex ?? 0,
          isHost: false,
        );

    _setupCallbacks();

    if (!skipNearbyStart) {
      await _nearbyService.startDiscovery(
        playerName: _localPlayer!.name,
      );
    }

    notifyListeners();
  }

  /// إعداد callbacks للاستماع للرسائل (ربط وحيد عبر onMessageFromEndpoint لمنع التكرار)
  void _setupCallbacks() {
    _nearbyService.onMessageReceived = null;
    _nearbyService.onMessageFromEndpoint = _handleMessageFromEndpoint;
    _nearbyService.onPlayerConnected = _handlePlayerConnected;
    _nearbyService.onPlayerDisconnected = _handlePlayerDisconnected;
  }

  Future<void> _broadcast(ChallengeMessage message) {
    if (broadcastMessageOverride != null) {
      return broadcastMessageOverride!(message);
    }
    return _nearbyService.broadcastMessage(message);
  }

  Future<void> _sendTo(String endpointId, ChallengeMessage message) {
    if (sendMessageOverride != null) {
      return sendMessageOverride!(endpointId, message);
    }
    return _nearbyService.sendMessage(endpointId, message);
  }

  @visibleForTesting
  void handleIncomingMessageForTesting(
    String endpointId,
    ChallengeMessage message,
  ) =>
      _handleMessageFromEndpoint(endpointId, message);

  @visibleForTesting
  void handleEndpointConnectedForTesting(
    String endpointId,
    String endpointName,
  ) =>
      _handlePlayerConnected(endpointId, endpointName);

  @visibleForTesting
  void handleEndpointDisconnectedForTesting(String endpointId) =>
      _handlePlayerDisconnected(endpointId);

  void _handleMessageFromEndpoint(String endpointId, ChallengeMessage message) {
    if (endpointId.isNotEmpty && message.senderId.isNotEmpty) {
      _endpointToPlayerId[endpointId] = message.senderId;
    }
    _handleMessage(message);
  }

  /// معالجة الرسائل الواردة
  void _handleMessage(ChallengeMessage message) {
    debugPrint('📩 Received message: ${message.type} from ${message.senderId}');

    switch (message.type) {
      case MessageType.challengeConfig:
        _handleChallengeConfig(message);
        break;
      case MessageType.playerReady:
        _handlePlayerReady(message);
        break;
      case MessageType.playerJoined:
        _handlePlayerJoined(message);
        break;
      case MessageType.playersSync:
        _handlePlayersSync(message);
        break;
      case MessageType.gameStart:
        _handleGameStart(message);
        break;
      case MessageType.questionStart:
        _handleQuestionStart(message);
        break;
      case MessageType.answerSubmitted:
        _handleAnswerSubmitted(message);
        break;
      case MessageType.answerResult:
        _handleAnswerResult(message);
        break;
      case MessageType.syncScores:
        _handleSyncScores(message);
        break;
      case MessageType.gameEnd:
        _handleGameEnd(message);
        break;
      case MessageType.disconnect:
        _handleDisconnect(message);
        break;
      default:
        debugPrint('⚠️ Unknown message type: ${message.type}');
        break;
    }
    notifyListeners();
  }

  void _handleChallengeConfig(ChallengeMessage message) {
    debugPrint('📦 Received challenge config from host');
    _config = ChallengeConfig.fromJson(message.data);

    // العميل يرسل معلوماته للمضيف ويضيف نفسه للقائمة
    if (!_isHost && _localPlayer != null) {
      debugPrint('📤 Sending playerJoined message to host');

      if (!_players.any((p) => p.id == _localPlayer!.id)) {
        _players.add(_localPlayer!);
      }

      unawaited(
        _broadcast(
          ChallengeMessage.playerJoined(
            _localPlayer!.id,
            _localPlayer!.name,
            _localPlayer!.avatarIndex,
          ),
        ),
      );
    }
  }

  void _handlePlayerReady(ChallengeMessage message) {
    final existingPlayer =
        _players.where((p) => p.id == message.senderId).firstOrNull;
    if (existingPlayer != null) {
      existingPlayer.isReady = true;
    }
  }

  void _handlePlayerJoined(ChallengeMessage message) {
    debugPrint('👤 Player joined: ${message.data['playerName']}');

    final player = MultiplayerPlayer(
      id: message.senderId,
      name: (message.data['playerName'] ?? 'لاعب').toString(),
      avatarIndex: (message.data['avatarIndex'] as num?)?.toInt() ?? 0,
      isReady: false,
      isConnected: true,
    );

    if (!_players.any((p) => p.id == player.id)) {
      _players.add(player);
      if (enableAudioSideEffects) SoundService().playPlayerJoin();
      debugPrint('✅ Added player to list. Total players: ${_players.length}');

      if (_isHost) {
        _broadcastPlayersList();
      }
    }
  }

  /// معالجة مزامنة قائمة اللاعبين (إضافة الجدد وإزالة المغادرين بدقة)
  void _handlePlayersSync(ChallengeMessage message) {
    debugPrint('🔄 Syncing players list');

    final playersData = message.data['players'] as List? ?? const [];
    final remoteIds = <String>{};
    bool newPlayerAdded = false;

    for (final playerJson in playersData) {
      if (playerJson is! Map) continue;
      final playerData = Map<String, dynamic>.from(playerJson);
      final playerId = (playerData['id'] ?? '').toString();
      if (playerId.isEmpty) continue;
      remoteIds.add(playerId);

      if (playerId == _localPlayer?.id) continue;

      final existingIdx = _players.indexWhere((p) => p.id == playerId);
      if (existingIdx < 0) {
        _players.add(MultiplayerPlayer.fromJson(playerData));
        newPlayerAdded = true;
      } else {
        _players[existingIdx].applyStatsJson(playerData);
      }
    }

    // إزالة اللاعبين الذين غادروا الغرفة مع الإبقاء على اللاعب المحلي
    if (remoteIds.isNotEmpty) {
      _players.removeWhere(
        (p) => p.id != _localPlayer?.id && !remoteIds.contains(p.id),
      );
    }

    if (newPlayerAdded && enableAudioSideEffects) {
      SoundService().playPlayerJoin();
    }

    debugPrint('✅ Players synced. Total: ${_players.length}');
  }

  void _handleGameStart(ChallengeMessage message) {
    debugPrint('🎮 Game starting! Received questions from host');
    if (enableAudioSideEffects) SoundService().playGameStart();

    final questionsData = message.data['questions'] as List? ?? const [];
    _questions = questionsData
        .whereType<Map>()
        .map((q) => Question.fromJson(Map<String, dynamic>.from(q)))
        .toList();
    _currentQuestionIndex = 0;
    _hasAnswered = false;
    _result = null;
    _gameStartTime = DateTime.now();
    _questionStartTime = DateTime.now();
    _state = ChallengeState.inProgress;

    debugPrint(
      '✅ Game started with ${_questions.length} questions. State: $_state',
    );
  }

  void _handleQuestionStart(ChallengeMessage message) {
    _currentQuestionIndex =
        (message.data['questionIndex'] as num?)?.toInt() ?? 0;
    _questionStartTime = DateTime.now();
    _hasAnswered = false;
  }

  void _handleAnswerSubmitted(ChallengeMessage message) {
    if (!_isHost) return;

    final playerId = message.senderId;
    final answerIndex = (message.data['answerIndex'] as num?)?.toInt() ?? -1;
    final timeMs = ((message.data['timeMs'] as num?)?.toInt() ?? 15000)
        .clamp(0, 15000);
    final questionIndex =
        (message.data['questionIndex'] as num?)?.toInt() ?? -1;

    final player = _players.where((p) => p.id == playerId).firstOrNull;
    if (player != null &&
        questionIndex >= 0 &&
        questionIndex < _questions.length) {
      final answeredSet =
          _answeredQuestionsByPlayer.putIfAbsent(playerId, () => <int>{});
      if (!answeredSet.add(questionIndex)) {
        return; // حارس منع مضاعفة احتساب نفس السؤال
      }

      player.currentQuestionIndex = questionIndex;
      final question = _questions[questionIndex];
      final correct = question.correctAnswerIndex == answerIndex;

      if (correct) {
        player.addScore(100, timeMs, _config?.speedMode ?? true);
      } else {
        player.recordWrongAnswer(timeMs);
      }

      if (questionIndex >= _questions.length - 1) {
        player.hasFinished = true;
      }
    }

    // بث النقاط والإحصاءات التفصيلية المحدّثة للجميع
    _broadcastScores();

    if (player != null && player.hasFinished) {
      _checkAllFinished(triggeredByRemote: true);
    }
  }

  void _handleAnswerResult(ChallengeMessage message) {
    final rawScores = message.data['playerScores'];
    if (rawScores is! Map) return;
    final scores = rawScores.map(
      (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
    );
    for (final player in _players) {
      if (scores.containsKey(player.id)) {
        player.score = scores[player.id]!;
      }
    }
  }

  void _applyIncomingStatsPayload({
    required dynamic rawScores,
    required dynamic rawStats,
  }) {
    final statsMap = rawStats is Map ? Map<String, dynamic>.from(rawStats) : null;
    final scoresMap = rawScores is Map
        ? rawScores.map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
          )
        : const <String, int>{};

    for (final player in _players) {
      final statEntry = statsMap?[player.id];
      if (statEntry is Map) {
        player.applyStatsJson(Map<String, dynamic>.from(statEntry));
      } else if (scoresMap.containsKey(player.id)) {
        player.score = scoresMap[player.id]!;
      }
    }
  }

  void _handleSyncScores(ChallengeMessage message) {
    _applyIncomingStatsPayload(
      rawScores: message.data['scores'],
      rawStats: message.data['playerStats'],
    );
  }

  void _handleGameEnd(ChallengeMessage message) {
    _cancelTimers();
    _state = ChallengeState.finished;
    _applyIncomingStatsPayload(
      rawScores: message.data['finalScores'],
      rawStats: message.data['playerStats'],
    );

    final winnerId = (message.data['winnerId'] ?? '').toString();
    final isDraw = message.data['isDraw'] as bool? ?? _detectDraw(_players);
    final duration = _gameStartTime != null
        ? DateTime.now().difference(_gameStartTime!)
        : Duration.zero;

    _result = ChallengeResult(
      players: List<MultiplayerPlayer>.from(_players),
      winnerId: winnerId,
      totalQuestions: _questions.length,
      duration: duration,
      isDraw: isDraw,
    );
  }

  void _handleDisconnect(ChallengeMessage message) {
    _players.removeWhere((p) => p.id == message.senderId);
    if (_isHost) {
      if (_players.length > 1) _broadcastPlayersList();
      _checkAllFinished();
    }
  }

  void _handlePlayerConnected(String endpointId, String endpointName) {
    debugPrint('✨ Player connected: $endpointName (ID: $endpointId)');

    if (_isHost && _config != null && _localPlayer != null) {
      debugPrint('📤 Host sending challenge config to new player');

      unawaited(
        _sendTo(
          endpointId,
          ChallengeMessage.challengeConfig(_localPlayer!.id, _config!.toJson()),
        ),
      );
    }
  }

  void _handlePlayerDisconnected(String endpointId) {
    final resolvedPlayerId = _endpointToPlayerId.remove(endpointId) ?? endpointId;
    debugPrint(
      '👋 Player disconnected: endpoint=$endpointId -> playerId=$resolvedPlayerId',
    );
    _players.removeWhere(
      (p) => p.id == resolvedPlayerId || p.id == endpointId,
    );

    if (_isHost) {
      if (_players.isNotEmpty) {
        _broadcastPlayersList();
      }
      if (_state == ChallengeState.inProgress) {
        _checkAllFinished();
      }
    }

    notifyListeners();
  }

  /// بث قائمة اللاعبين لجميع المتصلين
  void _broadcastPlayersList() {
    if (!_isHost || _localPlayer == null) return;

    final playersList = _players.map((p) => p.toJson()).toList();
    debugPrint('📡 Broadcasting players list: ${playersList.length} players');

    unawaited(
      _broadcast(
        ChallengeMessage.playersSync(_localPlayer!.id, playersList),
      ),
    );
  }

  Map<String, Map<String, dynamic>> _buildAllPlayerStats() => {
        for (final player in _players) player.id: player.toStatsJson(),
      };

  /// بث النقاط والإحصاءات التفصيلية لجميع اللاعبين
  void _broadcastScores() {
    if (_localPlayer == null) return;
    final scores = <String, int>{
      for (final player in _players) player.id: player.score,
    };
    unawaited(
      _broadcast(
        ChallengeMessage.syncScores(
          _localPlayer!.id,
          scores,
          playerStats: _buildAllPlayerStats(),
        ),
      ),
    );
  }

  /// إرسال إجابة (للاعب المحلي — مضيف أو ضيف)
  Future<void> submitAnswer(int answerIndex) async {
    if (_hasAnswered || _questionStartTime == null || _localPlayer == null) {
      return;
    }

    _hasAnswered = true;
    final rawElapsed = questionElapsedMsOverride != null
        ? questionElapsedMsOverride!()
        : DateTime.now().difference(_questionStartTime!).inMilliseconds;
    final timeMs = rawElapsed.clamp(0, 15000);

    final correct = currentQuestion?.correctAnswerIndex == answerIndex;
    if (correct) {
      _localPlayer!.addScore(100, timeMs, _config?.speedMode ?? true);
    } else {
      _localPlayer!.recordWrongAnswer(timeMs);
    }

    if (_isHost) {
      _answeredQuestionsByPlayer
          .putIfAbsent(_localPlayer!.id, () => <int>{})
          .add(_currentQuestionIndex);
      _broadcastScores();
    } else {
      await _broadcast(
        ChallengeMessage.answerSubmitted(
          _localPlayer!.id,
          _currentQuestionIndex,
          answerIndex,
          timeMs,
        ),
      );
    }

    notifyListeners();
  }

  /// بدء اللعبة (للمضيف فقط)
  Future<void> startGame({
    Duration startDelay = const Duration(seconds: 1),
  }) async {
    if (!_isHost || _config == null || _localPlayer == null) return;

    debugPrint('🎮 Host starting game...');

    await _loadQuestions();

    if (_questions.isEmpty) {
      debugPrint('❌ No questions loaded!');
      return;
    }

    debugPrint('✅ Loaded ${_questions.length} questions');

    _state = ChallengeState.starting;
    _answeredQuestionsByPlayer.clear();
    notifyListeners();

    debugPrint('📡 Broadcasting gameStart to all players');
    await _broadcast(
      ChallengeMessage.gameStart(
        _localPlayer!.id,
        _questions.map((q) => q.toJson()).toList(),
      ),
    );

    if (startDelay > Duration.zero) {
      await Future.delayed(startDelay);
    }

    _state = ChallengeState.inProgress;
    _gameStartTime = DateTime.now();
    _questionStartTime = DateTime.now();
    _hasAnswered = false;
    _startNextQuestionLocal();

    debugPrint('✅ Game in progress!');
  }

  /// تحميل الأسئلة حسب إعدادات التحدي (أوفلاين 100%)
  Future<void> _loadQuestions() async {
    if (_config == null) return;
    if (questionsLoaderOverride != null) {
      _questions = await questionsLoaderOverride!(_config!);
      return;
    }

    if (_config!.type == ChallengeType.bruteForce) {
      _questions = await loadRandomOfflineQuestions(_config!.questionCount);
    } else if (_config!.categoryId != null) {
      _questions = await QuestionService().loadAllQuestionsForCategory(
        _config!.categoryId!,
        includeCloudSoloQuestions: false,
      );

      if (_questions.length > _config!.questionCount) {
        _questions = _questions.take(_config!.questionCount).toList();
      }
    }
  }

  /// تحميل أسئلة عشوائية أوفلاين من جميع الأقسام الـ 6 وجميع المستويات (1..10)
  @visibleForTesting
  Future<List<Question>> loadRandomOfflineQuestions(int count) async {
    final allQuestions = <Question>[];

    for (final category in allOfflineCategories) {
      try {
        final questions = await QuestionService().loadAllQuestionsForCategory(
          category,
          shuffleQuestions: true,
          shuffleOptions: true,
          includeCloudSoloQuestions: false,
        );
        allQuestions.addAll(questions);
      } catch (e) {
        debugPrint('Offline bruteForce load notice ($category): $e');
      }
    }

    allQuestions.shuffle();
    return allQuestions.take(count).toList();
  }

  /// بدء السؤال التالي محلياً
  void _startNextQuestionLocal() {
    _questionStartTime = DateTime.now();
    _hasAnswered = false;
    notifyListeners();
  }

  /// الانتقال للسؤال التالي
  void nextQuestion() {
    _currentQuestionIndex++;
    if (_localPlayer != null) {
      _localPlayer!.currentQuestionIndex = _currentQuestionIndex;
    }

    if (_currentQuestionIndex >= _questions.length) {
      if (_localPlayer != null) {
        _localPlayer!.hasFinished = true;
      }

      if (_isHost) {
        _broadcastScores();
        _checkAllFinished();
      } else {
        notifyListeners();
      }
      return;
    }

    _startNextQuestionLocal();
  }

  /// التحقق مما إذا انتهى الجميع، مع مؤقت أمان يمنع التعليق الأبدي
  void _checkAllFinished({bool triggeredByRemote = false}) {
    if (!_isHost || _state == ChallengeState.finished || _players.isEmpty) {
      return;
    }

    final allFinished = _players.every((p) => p.hasFinished);
    if (allFinished) {
      _finishSafetyTimer?.cancel();
      _finishSafetyTimer = null;
      if (triggeredByRemote && endGameGraceDuration > Duration.zero) {
        _remoteEndGraceTimer?.cancel();
        _remoteEndGraceTimer = Timer(endGameGraceDuration, _endGame);
      } else {
        _endGame();
      }
      return;
    }

    // إذا أنهى المضيف وبقي ضيف لم يصل جوابه الأخير، نضع مهلة أمان لمنع التجمّد الأبدي
    if ((_localPlayer?.hasFinished ?? false) && _finishSafetyTimer == null) {
      _finishSafetyTimer = Timer(finishSafetyTimeout, _endGame);
    }
  }

  bool _detectDraw(List<MultiplayerPlayer> list) {
    if (list.length < 2) return false;
    final sorted = List<MultiplayerPlayer>.from(list)
      ..sort(ChallengeResult.comparePlayers);
    return ChallengeResult.comparePlayers(sorted[0], sorted[1]) == 0;
  }

  /// إنهاء اللعبة وإرسال النتيجة الكاملة (النقاط + الصحيح + الخطأ + الوقت) لجميع الأجهزة
  void _endGame() {
    if (_state == ChallengeState.finished || _players.isEmpty) return;
    _cancelTimers();
    _state = ChallengeState.finished;

    final sorted = List<MultiplayerPlayer>.from(_players)
      ..sort(ChallengeResult.comparePlayers);
    final winner = sorted.first;
    final isDraw = _detectDraw(sorted);

    final scores = <String, int>{
      for (final player in _players) player.id: player.score,
    };
    final playerStats = _buildAllPlayerStats();
    final duration = _gameStartTime != null
        ? DateTime.now().difference(_gameStartTime!)
        : Duration.zero;

    _result = ChallengeResult(
      players: List<MultiplayerPlayer>.from(_players),
      winnerId: winner.id,
      totalQuestions: _questions.length,
      duration: duration,
      isDraw: isDraw,
    );

    if (_localPlayer != null) {
      unawaited(
        _broadcast(
          ChallengeMessage.gameEnd(
            _localPlayer!.id,
            scores,
            winner.id,
            playerStats: playerStats,
            isDraw: isDraw,
          ),
        ),
      );
    }

    notifyListeners();
  }

  void _cancelTimers() {
    _finishSafetyTimer?.cancel();
    _finishSafetyTimer = null;
    _remoteEndGraceTimer?.cancel();
    _remoteEndGraceTimer = null;
  }

  /// تنظيف وإعادة التعيين
  Future<void> reset({bool stopNearby = true}) async {
    _cancelTimers();
    if (stopNearby) {
      await _nearbyService.stopAll();
    }
    _state = ChallengeState.waiting;
    _config = null;
    _players.clear();
    _endpointToPlayerId.clear();
    _answeredQuestionsByPlayer.clear();
    _questions.clear();
    _currentQuestionIndex = 0;
    _gameStartTime = null;
    _questionStartTime = null;
    _result = null;
    _isHost = false;
    _hasAnswered = false;
    notifyListeners();
  }
}
