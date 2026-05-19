part of '../../mss_package.dart';

class SharedScreenTrack {
  const SharedScreenTrack({
    required this.videoTrack,
    required this.label,
    required this.identity,
    required this.audioTrackSid,
    required this.audioMuted,
    required this.isLocal,
  });

  final VideoTrack videoTrack;
  final String label;
  final String identity;
  final String? audioTrackSid;
  final bool audioMuted;
  final bool isLocal;

  bool get hasAudio => audioTrackSid != null;
}

enum ModeratorExitAction { normal, endAll, transfer }
