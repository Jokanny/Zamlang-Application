import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short sounds that react to an answer.
enum SoundEffect {
  correct('sounds/correct.wav'),
  wrong('sounds/wrong.mp3');

  const SoundEffect(this.asset);

  /// Path under assets/, as audioplayers' [AssetSource] expects.
  final String asset;
}

/// Plays pronunciation clips and answer sounds. The backend sends clip URLs
/// relative to the API ("/api/audio/bemba/muli_shani?v=..."); [play] resolves them.
///
/// Tests replace this with a fake, since the audio plugin isn't available there.
abstract class Speaker {
  /// Plays [url], stopping whatever clip was playing. A null url does nothing.
  Future<void> play(String? url);

  /// Plays a feedback sound and completes when it has finished, so whatever
  /// comes next (e.g. reading the answer aloud) doesn't talk over it. It has
  /// its own channel, so it doesn't cut off a clip.
  Future<void> effect(SoundEffect effect);

  /// Loads the feedback sounds ahead of time, so they play the instant an
  /// answer is checked instead of after a download.
  Future<void> preloadEffects();

  Future<void> stop();
}

class AudioSpeaker implements Speaker {
  AudioSpeaker(this.baseUrl);

  final String baseUrl;
  AudioPlayer? _player;
  // One player per feedback sound, each keeping its sound loaded.
  final _effects = <SoundEffect, AudioPlayer>{};
  final _loaded = <SoundEffect, Future<void>>{};

  @override
  Future<void> play(String? url) async {
    if (url == null) return;
    final player = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    try {
      await player.stop();
      await player.play(UrlSource(Uri.parse(baseUrl).resolve(url).toString()));
    } catch (e) {
      // A clip that fails to load shouldn't interrupt the lesson.
      debugPrint('Could not play $url: $e');
    }
  }

  Future<void> _load(SoundEffect effect) => _loaded[effect] ??= () async {
        // ReleaseMode.stop keeps the sound loaded after it finishes playing.
        final player = _effects[effect] = AudioPlayer();
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource(effect.asset));
      }();

  @override
  Future<void> preloadEffects() async {
    for (final effect in SoundEffect.values) {
      try {
        await _load(effect);
      } catch (e) {
        _loaded.remove(effect); // try again on the next lesson
        debugPrint('Could not load ${effect.name} sound: $e');
      }
    }
  }

  @override
  Future<void> effect(SoundEffect effect) async {
    try {
      await _load(effect);
      final player = _effects[effect]!;
      await player.stop(); // rewind, in case it is still playing
      final finished = player.onPlayerComplete.first;
      await player.resume();
      // The cap keeps a lesson moving if the end event never arrives.
      await finished.timeout(const Duration(seconds: 4), onTimeout: () {});
    } catch (e) {
      _loaded.remove(effect);
      debugPrint('Could not play ${effect.name} sound: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player?.stop();
      for (final player in _effects.values) {
        await player.stop();
      }
    } catch (_) {}
  }
}
