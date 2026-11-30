import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/station1_photo_store.dart';

/// Single source of truth for hunt progress. Every mutation is persisted to
/// SharedPreferences immediately so closing the app never loses progress.
class GameState extends ChangeNotifier {
  GameState._(this._prefs, this.photoStore);

  /// Fixed circular order of the first six stations (SPEC §2).
  static const List<int> circularOrder = [4, 1, 2, 7, 3, 6];

  /// Final station, always the 7th step for every team.
  static const int finalStation = 5;

  /// Step index at which the final station opens.
  static const int finalStepIndex = 6;

  /// Total number of steps (6 circular + final).
  static const int totalSteps = 7;

  static const String adminPin = '643216';

  /// The five possible secret group words (SPEC §5/§6) and the "shamash"
  /// (middle) letter of each, used by Station 5.
  static const List<String> groupWords = [
    'חנוכה',
    'מכבים',
    'מלחמה',
    'חשמונאי',
    'שלהבת',
  ];

  static const double minFontScale = 0.85;
  static const double maxFontScale = 1.5;
  static const double defaultFontScale = 1.0;

  // Persistence keys.
  static const _kStartStation = 'startStation';
  static const _kGroupWord = 'groupWord';
  static const _kApiKey = 'apiKey';
  static const _kStepIndex = 'currentStepIndex';
  static const _kIsFinished = 'isFinished';
  static const _kFontScale = 'fontScale';
  static const _kStation1Photos = 'station1Photos';
  static const _kStation1Status = 'station1Status';
  static const _kStation1Words = 'station1Words';
  static const _kStation1PendingSlot = 'station1PendingSlot';

  final SharedPreferences _prefs;

  int? _startStation;
  String _groupWord = '';
  String _apiKey = '';
  int _currentStepIndex = 0;
  bool _isFinished = false;
  double _fontScale = defaultFontScale;
  Map<String, String> _station1Photos = {};
  Map<String, String> _station1Status = {};
  Map<String, String> _station1Words = {};
  String? _station1PendingSlot;

  /// Admin mode is intentionally session-only: it is never persisted, so a
  /// restarted app always comes back locked.
  bool _adminMode = false;

  /// Persistent storage for Station 1 photos; cleaned whenever Station 1's
  /// progress is cleared.
  final Station1PhotoStore photoStore;

  /// Loads persisted state (or defaults when none exists).
  static Future<GameState> load({Station1PhotoStore? photoStore}) async {
    final prefs = await SharedPreferences.getInstance();
    final state = GameState._(prefs, photoStore ?? Station1PhotoStore())
      .._readFromPrefs();
    return state;
  }

  void _readFromPrefs() {
    final start = _prefs.getInt(_kStartStation);
    _startStation = (start != null && circularOrder.contains(start))
        ? start
        : null;
    _groupWord = _prefs.getString(_kGroupWord) ?? '';
    _apiKey = _prefs.getString(_kApiKey) ?? '';
    _currentStepIndex = (_prefs.getInt(_kStepIndex) ?? 0).clamp(
      0,
      finalStepIndex,
    );
    _isFinished = _prefs.getBool(_kIsFinished) ?? false;
    _fontScale = (_prefs.getDouble(_kFontScale) ?? defaultFontScale).clamp(
      minFontScale,
      maxFontScale,
    );
    _station1Photos = _decodeMap(_prefs.getString(_kStation1Photos));
    _station1Status = _decodeMap(_prefs.getString(_kStation1Status));
    _station1Words = _decodeMap(_prefs.getString(_kStation1Words));
    _station1PendingSlot = _prefs.getString(_kStation1PendingSlot);
  }

  static Map<String, String> _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {
      // Corrupt data: fall through to an empty map rather than crashing.
    }
    return {};
  }

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------

  int? get startStation => _startStation;
  String get groupWord => _groupWord;
  String get apiKey => _apiKey;
  int get currentStepIndex => _currentStepIndex;
  bool get isFinished => _isFinished;
  double get fontScale => _fontScale;
  bool get adminMode => _adminMode;
  Map<String, String> get station1Photos => Map.unmodifiable(_station1Photos);
  Map<String, String> get station1Status => Map.unmodifiable(_station1Status);
  Map<String, String> get station1Words => Map.unmodifiable(_station1Words);

  /// Slot whose camera capture was in flight; used to recover a photo if
  /// Android killed the app while the camera was open.
  String? get station1PendingSlot => _station1PendingSlot;

  /// True once a valid START QR has been applied.
  bool get hasStarted => _startStation != null;

  /// The team's full 7-step route, e.g. start=2 → [2, 7, 3, 6, 4, 1, 5].
  List<int> get route => routeFor(_startStation);

  static List<int> routeFor(int? startStation) {
    if (startStation == null) return const [];
    final offset = circularOrder.indexOf(startStation);
    if (offset < 0) return const [];
    return [
      for (var i = 0; i < circularOrder.length; i++)
        circularOrder[(offset + i) % circularOrder.length],
      finalStation,
    ];
  }

  /// Station ID for a given step index, or null when the game hasn't started.
  int? stationForStep(int stepIndex) {
    final r = route;
    if (r.isEmpty || stepIndex < 0 || stepIndex >= r.length) return null;
    return r[stepIndex];
  }

  /// Station the team is currently on (null before start / after finish).
  int? get currentStation =>
      _isFinished ? null : stationForStep(_currentStepIndex);

  bool get isOnFinalStation =>
      hasStarted && !_isFinished && _currentStepIndex == finalStepIndex;

  // ---------------------------------------------------------------------------
  // Game flow
  // ---------------------------------------------------------------------------

  /// Applies a START QR. Resets progress for the new team.
  Future<void> startGame({
    required int startStation,
    required String groupWord,
    required String apiKey,
  }) async {
    if (!circularOrder.contains(startStation)) {
      throw ArgumentError.value(startStation, 'startStation');
    }
    _startStation = startStation;
    _groupWord = groupWord;
    _apiKey = apiKey;
    _currentStepIndex = 0;
    _isFinished = false;
    _clearStation1InMemory();
    await _persistAll();
    await _deleteStation1Photos();
    notifyListeners();
  }

  /// Marks the current station complete (normal success or GUIDE|PASS) and
  /// advances. Completing the final station finishes the game.
  Future<void> completeCurrentStation() async {
    if (!hasStarted || _isFinished) return;
    final leavingStation1 = currentStation == 1;
    if (_currentStepIndex >= finalStepIndex) {
      _isFinished = true;
    } else {
      _currentStepIndex++;
    }
    // Persist the advance first: if the app dies in between, the team has
    // still moved on, and leftover Station 1 data is merely unused.
    await _persistProgress();
    if (leavingStation1) await _clearStation1Prefs();
    notifyListeners();
  }

  /// A guide's `GUIDE|PASS` override: completes the current station
  /// regardless of its state and advances (SPEC §3).
  Future<void> applyGuidePass() => completeCurrentStation();

  // ---------------------------------------------------------------------------
  // Station 1 in-progress data
  // ---------------------------------------------------------------------------

  Future<void> setStation1Photo(String slot, String? path) async {
    if (path == null) {
      _station1Photos.remove(slot);
    } else {
      _station1Photos[slot] = path;
    }
    await _prefs.setString(_kStation1Photos, jsonEncode(_station1Photos));
    notifyListeners();
  }

  Future<void> setStation1Status(String slot, String? status) async {
    if (status == null) {
      _station1Status.remove(slot);
    } else {
      _station1Status[slot] = status;
    }
    await _prefs.setString(_kStation1Status, jsonEncode(_station1Status));
    notifyListeners();
  }

  Future<void> setStation1Word(String slot, String word) async {
    _station1Words[slot] = word;
    await _prefs.setString(_kStation1Words, jsonEncode(_station1Words));
    // No notify: the text field already shows the value.
  }

  Future<void> setStation1PendingSlot(String? slot) async {
    _station1PendingSlot = slot;
    if (slot == null) {
      await _prefs.remove(_kStation1PendingSlot);
    } else {
      await _prefs.setString(_kStation1PendingSlot, slot);
    }
  }

  Future<void> clearStation1Progress() async {
    await _clearStation1Prefs();
    notifyListeners();
  }

  void _clearStation1InMemory() {
    _station1Photos = {};
    _station1Status = {};
    _station1Words = {};
    _station1PendingSlot = null;
  }

  Future<void> _clearStation1Prefs() async {
    _clearStation1InMemory();
    await Future.wait([
      _prefs.remove(_kStation1Photos),
      _prefs.remove(_kStation1Status),
      _prefs.remove(_kStation1Words),
      _prefs.remove(_kStation1PendingSlot),
    ]);
    await _deleteStation1Photos();
  }

  /// Best effort: a failure here must never block game progress.
  Future<void> _deleteStation1Photos() async {
    try {
      await photoStore.clearAll();
    } catch (e) {
      debugPrint('Station 1 photo cleanup failed: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Future<void> setFontScale(double value) async {
    final v = double.parse(
      value.clamp(minFontScale, maxFontScale).toStringAsFixed(2),
    );
    if (v == _fontScale) return;
    _fontScale = v;
    await _prefs.setDouble(_kFontScale, v);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Admin
  // ---------------------------------------------------------------------------

  /// Returns true and enables admin mode when [pin] is correct.
  bool unlockAdmin(String pin) {
    if (pin.trim() != adminPin) return false;
    _adminMode = true;
    notifyListeners();
    return true;
  }

  void lockAdmin() {
    if (!_adminMode) return;
    _adminMode = false;
    notifyListeners();
  }

  void _requireAdmin() {
    if (!_adminMode) throw StateError('Admin mode is locked');
  }

  /// Jumps to an arbitrary step (0..6) in the team's route.
  Future<void> adminJumpToStep(int stepIndex) async {
    _requireAdmin();
    if (!hasStarted) return;
    _currentStepIndex = stepIndex.clamp(0, finalStepIndex);
    _isFinished = false;
    await _persistProgress();
    notifyListeners();
  }

  /// Jumps to a station by ID. If no team is configured yet, a default team
  /// starting at that station is created (Station 5 uses the first circular
  /// station as the start) so stations can be tested without a START QR.
  Future<void> adminJumpToStation(int stationId) async {
    _requireAdmin();
    if (!hasStarted) {
      final start = circularOrder.contains(stationId)
          ? stationId
          : circularOrder.first;
      _startStation = start;
      await _prefs.setInt(_kStartStation, start);
    }
    final step = route.indexOf(stationId);
    if (step < 0) return;
    await adminJumpToStep(step);
  }

  Future<void> adminPreviousStep() async {
    _requireAdmin();
    if (!hasStarted) return;
    if (_isFinished) {
      await adminJumpToStep(finalStepIndex);
    } else if (_currentStepIndex > 0) {
      await adminJumpToStep(_currentStepIndex - 1);
    }
  }

  /// Admin "Simulate Guide Pass": identical effect to scanning GUIDE|PASS.
  Future<void> adminSimulateGuidePass() async {
    _requireAdmin();
    await applyGuidePass();
  }

  Future<void> adminFinishGame() async {
    _requireAdmin();
    if (!hasStarted) {
      _startStation = circularOrder.first;
      await _prefs.setInt(_kStartStation, _startStation!);
    }
    _currentStepIndex = finalStepIndex;
    _isFinished = true;
    await _persistProgress();
    notifyListeners();
  }

  /// Returns to the Start Scan screen without wiping the stored group word /
  /// API key (they stay pre-filled in Manual Start Config).
  Future<void> adminShowStartScreen() async {
    _requireAdmin();
    _startStation = null;
    _currentStepIndex = 0;
    _isFinished = false;
    await Future.wait([
      _prefs.remove(_kStartStation),
      _prefs.setInt(_kStepIndex, 0),
      _prefs.setBool(_kIsFinished, false),
      _clearStation1Prefs(),
    ]);
    notifyListeners();
  }

  /// Edits the team configuration in place without touching progress.
  Future<void> adminUpdateTeam({
    int? startStation,
    String? groupWord,
    String? apiKey,
  }) async {
    _requireAdmin();
    if (startStation != null) {
      if (!circularOrder.contains(startStation)) {
        throw ArgumentError.value(startStation, 'startStation');
      }
      _startStation = startStation;
    }
    if (groupWord != null) _groupWord = groupWord;
    if (apiKey != null) _apiKey = apiKey;
    await _persistAll();
    notifyListeners();
  }

  /// Wipes all game progress and team data, returning to the Start Scan
  /// screen. The font-size preference is kept.
  Future<void> adminResetGame() async {
    _requireAdmin();
    _startStation = null;
    _groupWord = '';
    _apiKey = '';
    _currentStepIndex = 0;
    _isFinished = false;
    await Future.wait([
      _prefs.remove(_kStartStation),
      _prefs.remove(_kGroupWord),
      _prefs.remove(_kApiKey),
      _prefs.remove(_kStepIndex),
      _prefs.remove(_kIsFinished),
      _clearStation1Prefs(),
    ]);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Persistence helpers
  // ---------------------------------------------------------------------------

  Future<void> _persistProgress() async {
    await Future.wait([
      _prefs.setInt(_kStepIndex, _currentStepIndex),
      _prefs.setBool(_kIsFinished, _isFinished),
    ]);
  }

  Future<void> _persistAll() async {
    await Future.wait([
      if (_startStation != null)
        _prefs.setInt(_kStartStation, _startStation!)
      else
        _prefs.remove(_kStartStation),
      _prefs.setString(_kGroupWord, _groupWord),
      _prefs.setString(_kApiKey, _apiKey),
      _prefs.setInt(_kStepIndex, _currentStepIndex),
      _prefs.setBool(_kIsFinished, _isFinished),
      _prefs.setDouble(_kFontScale, _fontScale),
      _prefs.setString(_kStation1Photos, jsonEncode(_station1Photos)),
      _prefs.setString(_kStation1Status, jsonEncode(_station1Status)),
      _prefs.setString(_kStation1Words, jsonEncode(_station1Words)),
      if (_station1PendingSlot != null)
        _prefs.setString(_kStation1PendingSlot, _station1PendingSlot!)
      else
        _prefs.remove(_kStation1PendingSlot),
    ]);
  }
}
