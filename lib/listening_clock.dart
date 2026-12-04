import 'dart:math' as math;

/// Credits time only when the audio position advances with the playback clock.
class ListeningClock {
  String? _trackId;
  Duration? _position;
  Duration? _sampleTime;

  void reset() {
    _trackId = null;
    _position = null;
    _sampleTime = null;
  }

  Duration sample(String trackId, Duration position, Duration sampleTime) {
    final lastPosition = _position;
    final lastSampleTime = _sampleTime;
    final sameTrack = _trackId == trackId;
    _trackId = trackId;
    _position = position;
    _sampleTime = sampleTime;

    if (!sameTrack || lastPosition == null || lastSampleTime == null) {
      return Duration.zero;
    }

    final elapsed = sampleTime - lastSampleTime;
    final played = position - lastPosition;
    if (elapsed <= Duration.zero ||
        played <= Duration.zero ||
        elapsed > const Duration(seconds: 2) ||
        played > elapsed + const Duration(milliseconds: 200)) {
      return Duration.zero;
    }
    return Duration(
      microseconds: math.min(elapsed.inMicroseconds, played.inMicroseconds),
    );
  }
}
