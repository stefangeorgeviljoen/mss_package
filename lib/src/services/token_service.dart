part of '../../mss_package.dart';

class TokenService {
  TokenService(this.endpoint);

  final String endpoint;

  Future<LiveKitCredentials> createToken({
    required String roomName,
    required String identity,
    required String displayName,
    String? pin,
  }) async {
    final response = await http.post(
      Uri.parse(endpoint),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'identity': identity,
        'name': displayName,
        if (pin != null && pin.isNotEmpty) 'pin': pin,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TokenEndpointException(
        statusCode: response.statusCode,
        body: response.body,
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['token'] as String?;
    final liveKitUrl = (data['url'] ?? data['livekitUrl']) as String?;
    if (token == null ||
        token.isEmpty ||
        liveKitUrl == null ||
        liveKitUrl.isEmpty) {
      throw const MagoServiceException(
        'The Mago Screen Share Service gave an incomplete connection response.',
      );
    }
    return LiveKitCredentials(liveKitUrl: liveKitUrl, token: token);
  }

  Future<void> kickParticipant({
    required String roomName,
    required String identity,
    required String moderatorIdentity,
  }) async {
    final response = await http.post(
      _siblingEndpoint('/kick'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'identity': identity,
        'moderatorIdentity': moderatorIdentity,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagoServiceException.fromResponse(
        response,
        fallback:
            'The Mago Screen Share Service could not remove that screen share.',
      );
    }
  }

  Future<void> transferModerator({
    required String roomName,
    required String fromIdentity,
    required String toIdentity,
  }) async {
    final response = await http.post(
      _siblingEndpoint('/moderator'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'fromIdentity': fromIdentity,
        'toIdentity': toIdentity,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagoServiceException.fromResponse(
        response,
        fallback:
            'The Mago Screen Share Service could not change the moderator.',
      );
    }
  }

  Future<void> setRoomLocked({
    required String roomName,
    required String moderatorIdentity,
    required bool locked,
  }) async {
    final response = await http.post(
      _siblingEndpoint('/room-lock'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'moderatorIdentity': moderatorIdentity,
        'locked': locked,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagoServiceException.fromResponse(
        response,
        fallback:
            'The Mago Screen Share Service could not update the room lock.',
      );
    }
  }

  Future<void> setPinRequired({
    required String roomName,
    required String identity,
    required bool pinRequired,
  }) async {
    final response = await http.post(
      _siblingEndpoint('/room-pin'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'identity': identity,
        'pinRequired': pinRequired,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagoServiceException.fromResponse(
        response,
        fallback:
            'The Mago Screen Share Service could not update the PIN setting.',
      );
    }
  }

  Future<void> setManualDisplayShares({
    required String roomName,
    required String moderatorIdentity,
    required bool manualDisplay,
  }) async {
    final response = await http.post(
      _siblingEndpoint('/share-display-mode'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'moderatorIdentity': moderatorIdentity,
        'manualDisplay': manualDisplay,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagoServiceException.fromResponse(
        response,
        fallback:
            'The Mago Screen Share Service could not update the display mode.',
      );
    }
  }

  Future<void> setScreenAudioMuted({
    required String roomName,
    required String identity,
    required String moderatorIdentity,
    required String trackSid,
    required bool muted,
  }) async {
    final response = await http.post(
      _siblingEndpoint('/audio-mute'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'room': roomName,
        'identity': identity,
        'moderatorIdentity': moderatorIdentity,
        'trackSid': trackSid,
        'muted': muted,
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MagoServiceException.fromResponse(
        response,
        fallback:
            'The Mago Screen Share Service could not update screen audio.',
      );
    }
  }

  Uri _siblingEndpoint(String path) {
    final uri = Uri.parse(endpoint);
    final segments = uri.pathSegments.toList();
    if (segments.isNotEmpty) {
      segments.removeLast();
    }
    segments.add(path.replaceFirst(RegExp(r'^/'), ''));
    return uri.replace(pathSegments: segments);
  }
}

class LiveKitCredentials {
  const LiveKitCredentials({required this.liveKitUrl, required this.token});

  final String liveKitUrl;
  final String token;
}

class MagoServiceException implements Exception {
  const MagoServiceException(this.message);

  factory MagoServiceException.fromResponse(
    http.Response response, {
    required String fallback,
  }) {
    return MagoServiceException(
      _messageFromServiceResponse(response, fallback: fallback),
    );
  }

  final String message;

  @override
  String toString() => message;
}

class TokenEndpointException implements Exception {
  const TokenEndpointException({required this.statusCode, required this.body});

  final int statusCode;
  final String body;

  String get friendlyMessage {
    return _messageFromStatusCode(
      statusCode,
      serverMessage: _errorMessageFromBody(body),
    );
  }

  @override
  String toString() => friendlyMessage;
}
