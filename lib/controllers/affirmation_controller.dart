import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/affirmations.dart';
import '../services/affirmation_service.dart';

class AffirmationController extends ChangeNotifier {
  final Random _random;
  final AffirmationService _service;
  final String? userId;

  String currentAffirmation = affirmations.first;
  List<String> favorites = [];

  bool isLoading = true;
  bool hasLoadError = false;
  bool isUpdatingFavorite = false;
  String? errorMessage;
  int _loadGeneration = 0;
  bool _disposed = false;

  factory AffirmationController({
    AffirmationService? service,
    String? userId,
    Random? random,
  }) {
    final resolvedService = service ?? AffirmationService(userId: userId);
    return AffirmationController._(
      service: resolvedService,
      userId: userId ?? resolvedService.ownerUserId,
      random: random,
    );
  }

  AffirmationController._({
    required AffirmationService service,
    required this.userId,
    Random? random,
  }) : _service = service,
       _random = random ?? Random() {
    loadFavorites();
  }

  bool get _hasActiveAccount =>
      userId == null || _service.activeUserId == userId;

  Future<void> loadFavorites() async {
    final generation = ++_loadGeneration;
    isLoading = true;
    hasLoadError = false;
    errorMessage = null;
    _notify();

    try {
      if (!_hasActiveAccount) {
        favorites = [];
        throw StateError('Authentication changed.');
      }
      final loaded = await _service.getFavorites();
      if (_disposed || generation != _loadGeneration) return;
      if (!_hasActiveAccount) {
        _resetAfterAccountChange();
        return;
      }
      favorites = loaded.toSet().toList();
      isLoading = false;
      hasLoadError = false;
      _notify();
    } catch (error) {
      debugPrint('Favorite loading failed (${error.runtimeType}).');
      if (_disposed || generation != _loadGeneration) return;
      if (!_hasActiveAccount) {
        _resetAfterAccountChange();
        return;
      }
      favorites = [];
      isLoading = false;
      hasLoadError = true;
      errorMessage = 'Unable to load favorites. Please try again.';
      _notify();
    }
  }

  void nextAffirmation() {
    if (affirmations.length > 1) {
      final currentIndex = affirmations.indexOf(currentAffirmation);
      var nextIndex = _random.nextInt(affirmations.length - 1);
      if (nextIndex >= currentIndex) nextIndex++;
      currentAffirmation = affirmations[nextIndex];
    }
    _notify();
  }

  Future<bool> toggleFavorite([String? affirmation]) async {
    final target = affirmation ?? currentAffirmation;
    if (isUpdatingFavorite || !_hasActiveAccount) {
      errorMessage = 'Unable to update favorites. Please try again.';
      _notify();
      return false;
    }

    final isRemoving = favorites.contains(target);
    isUpdatingFavorite = true;
    errorMessage = null;
    _notify();

    try {
      if (isRemoving) {
        await _service.removeFavorite(target);
      } else {
        await _service.addFavorite(target);
      }

      if (_disposed) return false;
      if (!_hasActiveAccount) {
        _resetAfterAccountChange();
        return false;
      }
      favorites = isRemoving
          ? favorites.where((item) => item != target).toList()
          : {...favorites, target}.toList();
      isUpdatingFavorite = false;
      _notify();
      return true;
    } catch (error) {
      debugPrint('Favorite update failed (${error.runtimeType}).');
      if (!_disposed) {
        if (!_hasActiveAccount) {
          _resetAfterAccountChange();
          return false;
        }
        isUpdatingFavorite = false;
        errorMessage = isRemoving
            ? 'Unable to remove this favorite. Please try again.'
            : 'Unable to add this favorite. Please try again.';
        _notify();
      }
      return false;
    }
  }

  bool get isFavorite => favorites.contains(currentAffirmation);

  void _resetAfterAccountChange() {
    favorites = [];
    isLoading = false;
    isUpdatingFavorite = false;
    hasLoadError = true;
    errorMessage = 'Your account changed. Reload favorites to continue.';
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadGeneration++;
    super.dispose();
  }
}
