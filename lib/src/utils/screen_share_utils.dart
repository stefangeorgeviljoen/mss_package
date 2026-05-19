part of '../../mss_package.dart';

List<SharedScreenTrack> _screenTracks(Room? room) {
  if (room == null) return const [];
  final tracks = <SharedScreenTrack>[];
  for (final participant in room.remoteParticipants.values) {
    RemoteTrackPublication<RemoteAudioTrack>? screenAudio;
    for (final publication in participant.audioTrackPublications) {
      if (publication.source == TrackSource.screenShareAudio) {
        screenAudio = publication;
        break;
      }
    }
    for (final publication in participant.videoTrackPublications) {
      final track = publication.track;
      if (publication.isScreenShare && track is RemoteVideoTrack) {
        tracks.add(
          SharedScreenTrack(
            videoTrack: track,
            label: participant.name.isNotEmpty
                ? participant.name
                : participant.identity,
            identity: participant.identity,
            audioTrackSid: screenAudio?.sid,
            audioMuted: screenAudio?.muted ?? false,
            isLocal: false,
          ),
        );
      }
    }
  }
  return tracks;
}

List<SharedScreenTrack> _moderatorControlScreens(Room? room) {
  return [?_localScreenTrack(room), ..._screenTracks(room)];
}

SharedScreenTrack? _localScreenTrack(Room? room) {
  final participant = room?.localParticipant;
  final identity = participant?.identity;
  if (participant == null || identity == null) return null;

  LocalTrackPublication<LocalAudioTrack>? screenAudio;
  for (final publication in participant.audioTrackPublications) {
    if (publication.source == TrackSource.screenShareAudio) {
      screenAudio = publication;
      break;
    }
  }

  for (final publication in participant.videoTrackPublications) {
    final track = publication.track;
    if (publication.isScreenShare && track is LocalVideoTrack) {
      return SharedScreenTrack(
        videoTrack: track,
        label: participant.name.isNotEmpty ? participant.name : identity,
        identity: identity,
        audioTrackSid: screenAudio?.sid,
        audioMuted: screenAudio?.muted ?? false,
        isLocal: true,
      );
    }
  }

  return null;
}

LocalTrackPublication<LocalAudioTrack>? _localScreenAudioPublication(
  Room room,
  String audioTrackSid,
) {
  return _firstLocalScreenAudioPublication(room, trackSid: audioTrackSid);
}

LocalTrackPublication<LocalAudioTrack>? _firstLocalScreenAudioPublication(
  Room room, {
  String? trackSid,
}) {
  final participant = room.localParticipant;
  if (participant == null) return null;

  for (final publication in participant.audioTrackPublications) {
    if (publication.source != TrackSource.screenShareAudio) continue;
    if (trackSid == null || publication.sid == trackSid) return publication;
  }

  return null;
}

List<SharedScreenTrack> _otherScreenTracks(Room? room) {
  final localIdentity = room?.localParticipant?.identity;
  return _screenTracks(
    room,
  ).where((track) => track.identity != localIdentity).toList();
}

bool _isModeratorParticipant(RemoteParticipant participant) {
  return _metadataHasModeratorRole(participant.metadata);
}

bool _isLocalModerator(Room? room) {
  return _metadataHasModeratorRole(room?.localParticipant?.metadata);
}

bool _metadataHasModeratorRole(String? metadataValue) {
  try {
    final metadata = jsonDecode(metadataValue ?? '{}') as Map<String, dynamic>;
    return metadata['role'] == 'moderator';
  } catch (_) {
    return false;
  }
}

bool _roomLockedFromMetadata(String? metadataValue) {
  try {
    final metadata = jsonDecode(metadataValue ?? '{}') as Map<String, dynamic>;
    return metadata['locked'] == true;
  } catch (_) {
    return false;
  }
}

bool _roomManualDisplaySharesFromMetadata(String? metadataValue) {
  try {
    final metadata = jsonDecode(metadataValue ?? '{}') as Map<String, dynamic>;
    return metadata['manualDisplayShares'] == true;
  } catch (_) {
    return false;
  }
}

bool _roomPinRequiredFromMetadata(String? metadataValue) {
  try {
    final metadata = jsonDecode(metadataValue ?? '{}') as Map<String, dynamic>;
    return metadata['pinRequired'] != false;
  } catch (_) {
    return true;
  }
}

String _friendlyErrorMessage(Object error) {
  if (error is TokenEndpointException) return error.friendlyMessage;
  if (error is MagoServiceException) return error.message;

  final raw = error
      .toString()
      .replaceFirst(RegExp(r'^(Exception|Error):\s*'), '')
      .replaceAll('LiveKit', 'Mago Screen Share Service')
      .trim();
  if (raw.toLowerCase().contains('permission')) {
    return 'Please allow screen sharing when your browser asks.';
  }
  if (raw.toLowerCase().contains('cancel')) {
    return 'Screen sharing was cancelled.';
  }
  if (raw.contains('Mago Screen Share Service')) return raw;
  return 'Please try again.';
}

String _messageFromServiceResponse(
  http.Response response, {
  required String fallback,
}) {
  return _messageFromStatusCode(
    response.statusCode,
    serverMessage: _errorMessageFromBody(response.body),
    fallback: fallback,
  );
}

String _messageFromStatusCode(
  int statusCode, {
  String? serverMessage,
  String? fallback,
}) {
  final message = serverMessage?.trim();
  if (statusCode == 401) {
    return message?.isNotEmpty == true
        ? message!
        : 'The PIN was not accepted. Please check it and try again.';
  }
  if (statusCode == 403) {
    return message?.isNotEmpty == true
        ? message!
        : 'You do not have permission to do that.';
  }
  if (statusCode == 404) {
    return message?.isNotEmpty == true
        ? message!
        : 'The receiver is not ready yet. Please try again.';
  }
  if (statusCode == 423) {
    return message?.isNotEmpty == true
        ? message!
        : 'This room is locked and is not accepting new shares.';
  }
  if (statusCode >= 500) {
    return fallback ??
        'The Mago Screen Share Service is unavailable right now. Please try again.';
  }
  return message?.isNotEmpty == true
      ? message!
      : fallback ?? 'Something went wrong. Please try again.';
}

String? _errorMessageFromBody(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      final value = decoded['message'] ?? decoded['error'];
      if (value is String) return value;
    }
  } catch (_) {
    return null;
  }
  return null;
}

List<GridTilePlacement> _gridPlacementsFor({
  required int count,
  required double width,
  required double height,
}) {
  final rowCounts = _rowCountsFor(count);
  final rows = rowCounts.length;
  final columns = rowCounts.reduce(max);
  const tileAspectRatio = 16 / 9;
  const gap = 0.0;
  final maxTileWidth = (width - (columns - 1) * gap) / columns;
  final maxTileHeight = (height - (rows - 1) * gap) / rows;
  final tileWidth = max(
    0.0,
    min(maxTileWidth, maxTileHeight * tileAspectRatio),
  );
  final tileHeight = max(0.0, tileWidth / tileAspectRatio);
  final gridHeight = rows * tileHeight + (rows - 1) * gap;
  final topOffset = max(0.0, (height - gridHeight) / 2);

  final placements = <GridTilePlacement>[];
  for (var row = 0; row < rowCounts.length; row += 1) {
    final rowCount = rowCounts[row];
    final rowWidth = rowCount * tileWidth + (rowCount - 1) * gap;
    final leftOffset = max(0.0, (width - rowWidth) / 2);
    for (var column = 0; column < rowCount; column += 1) {
      placements.add(
        GridTilePlacement(
          left: leftOffset + column * (tileWidth + gap),
          top: topOffset + row * (tileHeight + gap),
          width: tileWidth,
          height: tileHeight,
        ),
      );
    }
  }

  return placements.take(count).toList();
}

List<int> _rowCountsFor(int count) {
  return switch (count) {
    <= 1 => [1],
    2 => [2],
    3 => [2, 1],
    4 => [2, 2],
    5 => [3, 2],
    6 => [3, 3],
    7 => [3, 3, 1],
    8 => [3, 3, 2],
    9 => [3, 3, 3],
    10 => [4, 3, 3],
    11 => [4, 4, 3],
    _ => [4, 4, 4],
  };
}

class GridTilePlacement {
  const GridTilePlacement({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;
}

String _generateCode() {
  final random = Random.secure();
  return List.generate(
    _codeLength,
    (_) => _codeAlphabet[random.nextInt(_codeAlphabet.length)],
  ).join();
}

String _clientIdentity() {
  return 'client-${DateTime.now().millisecondsSinceEpoch}-${_randomCode(4)}';
}

String _screenShareName(String identity) {
  final suffix = identity.split('-').last;
  return 'Screen $suffix';
}

String _randomCode(int length) {
  final random = Random.secure();
  return List.generate(
    length,
    (_) => _codeAlphabet[random.nextInt(_codeAlphabet.length)],
  ).join();
}

String? _validCodeOrNull(String? code) {
  final normalized = code?.trim().toUpperCase();
  if (normalized == null || !_codePattern.hasMatch(normalized)) return null;
  return normalized;
}

String _routeRoot(Uri uri) {
  if (uri.pathSegments.isEmpty) return '/';
  return '/${uri.pathSegments.first}';
}

String? _connectionCodeFromUri(Uri uri) {
  const keys = ['code', 'session', 'room', 'shareCode', 'connectionCode'];
  for (final key in keys) {
    final code = _codeFromValue(uri.queryParameters[key]);
    if (code != null) return code;
  }

  if (uri.pathSegments.length >= 2 &&
      (uri.pathSegments.first == 'host' ||
          uri.pathSegments.first == 'client')) {
    return _codeFromValue(uri.pathSegments[1]);
  }

  return null;
}

String? _codeFromValue(String? value) {
  if (value == null) return null;
  final trimmed = value.trim().toUpperCase();
  final directCode = _validCodeOrNull(trimmed);
  if (directCode != null) return directCode;

  final match = RegExp(
    r'(?:^|[^2-9A-HJ-KM-NP-Z])([2-9A-HJ-KM-NP-Z]{6})(?:[^2-9A-HJ-KM-NP-Z]|$)',
  ).firstMatch(trimmed);
  return match?.group(1);
}

bool _queryFlag(Uri uri, List<String> keys) {
  for (final key in keys) {
    if (!uri.queryParameters.containsKey(key)) continue;
    final value = uri.queryParameters[key]?.toLowerCase().trim();
    return value == null ||
        value.isEmpty ||
        value == '1' ||
        value == 'true' ||
        value == 'yes' ||
        value == 'on';
  }
  return false;
}

bool _queryBool(Uri uri, List<String> keys, {required bool defaultValue}) {
  for (final key in keys) {
    if (!uri.queryParameters.containsKey(key)) continue;
    final value = uri.queryParameters[key]?.toLowerCase().trim();
    if (value == null || value.isEmpty) return true;
    if (value == '1' || value == 'true' || value == 'yes' || value == 'on') {
      return true;
    }
    if (value == '0' || value == 'false' || value == 'no' || value == 'off') {
      return false;
    }
  }
  return defaultValue;
}

List<TextInputFormatter> _codeInputFormatters() {
  return [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
    TextInputFormatter.withFunction((oldValue, newValue) {
      final upper = newValue.text.toUpperCase();
      final filtered = upper
          .split('')
          .where(_codeAlphabet.contains)
          .take(_codeLength)
          .join();
      return TextEditingValue(
        text: filtered,
        selection: TextSelection.collapsed(offset: filtered.length),
      );
    }),
  ];
}

List<TextInputFormatter> _pinInputFormatters() {
  return [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(_pinLength),
  ];
}

String _pinForCode(String code) {
  var value = 0;
  for (final unit in code.codeUnits) {
    value = (value * 31 + unit) % 10000;
  }
  return value.toString().padLeft(_pinLength, '0');
}

String _roomName(String code) => 'screen-share-$code';

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
