part of '../../mss_package.dart';

class ClientPage extends StatefulWidget {
  const ClientPage({
    required this.initialConnectionCode,
    required this.tokenEndpoint,
    required this.autoStart,
    super.key,
  });

  final String? initialConnectionCode;
  final String tokenEndpoint;
  final bool autoStart;

  @override
  State<ClientPage> createState() => _ClientPageState();
}

class UnsupportedClientPage extends StatelessWidget {
  const UnsupportedClientPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'The client screen sharing page is only available in the web app.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _ClientPageState extends State<ClientPage> {
  late final TextEditingController _codeController;
  late final FocusNode _codeFocusNode;
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  final _hiddenIdentities = <String>{};
  Set<String>? _hiddenIdentitiesBeforeFocus;
  final _manualDisplayHandledIdentities = <String>{};
  String? _focusedIdentity;
  String? _largePreviewIdentity;
  bool _busy = false;
  bool _connected = false;
  bool _sharing = false;
  bool _isModerator = false;
  bool _roomLocked = false;
  bool _manualDisplayShares = false;
  bool _pinRequired = true;
  bool _manualDisplaySyncing = false;
  String? _status;

  String get _connectionCode => _codeController.text.trim().toUpperCase();

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(text: widget.initialConnectionCode);
    _codeFocusNode = FocusNode();
    if (widget.autoStart && widget.initialConnectionCode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _busy || _sharing) return;
        unawaited(_startSharing(automatic: true));
      });
    }
  }

  @override
  void dispose() {
    unawaited(_disconnect());
    _codeFocusNode.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _startSharing({bool automatic = false}) async {
    if (_busy || _sharing) return;

    if (_connected) {
      await _beginLocalScreenShare(automatic: automatic);
      return;
    }

    if (!_codePattern.hasMatch(_connectionCode)) {
      final message = 'Enter the 6 character receiver code first.';
      if (automatic) {
        setState(() => _status = message);
      } else {
        _showMessage(context, message);
      }
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Connecting to host $_connectionCode...';
    });

    try {
      final room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultScreenShareCaptureOptions: ScreenShareCaptureOptions(
            params: VideoParameters(dimensions: VideoDimensions(1920, 1080)),
          ),
          defaultVideoPublishOptions: VideoPublishOptions(
            screenShareEncoding: VideoEncoding(
              maxBitrate: 12 * 1000 * 1000,
              maxFramerate: 60,
            ),
            degradationPreference:
                DegradationPreference.maintainFramerateAndResolution,
          ),
        ),
      );
      final listener = room.createListener()
        ..on<ParticipantEvent>((_) => _refresh())
        ..on<DataReceivedEvent>(_handleClientControlMessage)
        ..on<RoomMetadataChangedEvent>((event) {
          if (!mounted) return;
          setState(() {
            _roomLocked = _roomLockedFromMetadata(event.metadata);
            _manualDisplayShares = _roomManualDisplaySharesFromMetadata(
              event.metadata,
            );
            _pinRequired = _roomPinRequiredFromMetadata(event.metadata);
          });
          unawaited(_syncManualDisplayGate());
        })
        ..on<RoomDisconnectedEvent>((event) {
          if (!mounted) return;
          setState(() {
            _connected = false;
            _sharing = false;
            _codeController.clear();
            _status = 'Disconnected from the Mago Screen Share Service.';
          });
        })
        ..on<LocalTrackUnpublishedEvent>((event) {
          if (!event.publication.isScreenShare || !mounted) return;
          unawaited(_disconnect());
          setState(() {
            _connected = false;
            _sharing = false;
            _codeController.clear();
            _status = 'Screen sharing stopped.';
          });
        });

      final identity = _clientIdentity();
      final credentials = await _createClientTokenWithOptionalPin(identity);
      await room.connect(credentials.liveKitUrl, credentials.token);

      if (!mounted) {
        await listener.dispose();
        await room.dispose();
        return;
      }
      setState(() {
        _room = room;
        _listener = listener;
        _roomLocked = _roomLockedFromMetadata(room.metadata);
        _manualDisplayShares = _roomManualDisplaySharesFromMetadata(
          room.metadata,
        );
        _pinRequired = _roomPinRequiredFromMetadata(room.metadata);
        _connected = true;
        _status = 'Connected to host $_connectionCode.';
      });

      final isModerator = await _claimModeratorIfFirst(room);
      if (isModerator) {
        await _setLocalParticipantName(room, 'Moderator');
      }

      if (!mounted) {
        await listener.dispose();
        await room.dispose();
        return;
      }
      setState(() {
        _room = room;
        _listener = listener;
        _isModerator = isModerator;
      });

      await _beginLocalScreenShare(automatic: true);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _status = automatic
            ? 'Automatic screen sharing could not start. ${_friendlyErrorMessage(error)} Press Start screen sharing to try again.'
            : 'Could not start sharing. ${_friendlyErrorMessage(error)}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _beginLocalScreenShare({bool automatic = false}) async {
    final room = _room;
    if (room == null || _sharing) return;

    setState(() {
      _busy = true;
      _status = 'Choose the screen or window to share.';
    });

    try {
      await room.localParticipant?.setScreenShareEnabled(
        true,
        captureScreenAudio: true,
      );
      if (!mounted) return;
      setState(() {
        _sharing = true;
        _status = 'Sharing to host $_connectionCode.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _status = automatic
            ? 'Automatic screen sharing could not start. ${_friendlyErrorMessage(error)} Press Start sharing to try again.'
            : 'Could not start sharing. ${_friendlyErrorMessage(error)}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<LiveKitCredentials> _createClientTokenWithOptionalPin(
    String identity,
  ) async {
    try {
      return await _createClientTokenWithReceiverRetry(identity: identity);
    } on TokenEndpointException catch (error) {
      if (error.statusCode != 401 || !mounted) rethrow;
      final pin = await _requestSharePin();
      if (pin == null) {
        throw const MagoServiceException('Enter the receiver PIN to continue.');
      }
      return _createClientTokenWithReceiverRetry(identity: identity, pin: pin);
    }
  }

  Future<LiveKitCredentials> _createClientTokenWithReceiverRetry({
    required String identity,
    String? pin,
  }) async {
    final deadline = DateTime.now().add(_receiverJoinRetryWindow);
    var attempt = 0;

    while (true) {
      attempt += 1;
      try {
        return await TokenService(widget.tokenEndpoint).createToken(
          roomName: _roomName(_connectionCode),
          identity: identity,
          displayName: _screenShareName(identity),
          pin: pin,
        );
      } on TokenEndpointException catch (error) {
        final shouldRetry =
            error.statusCode == 404 && DateTime.now().isBefore(deadline);
        if (!shouldRetry || !mounted) rethrow;

        setState(() {
          _status = attempt == 1
              ? 'Waiting for receiver $_connectionCode to come online...'
              : 'Still waiting for receiver $_connectionCode...';
        });
        await Future<void>.delayed(_receiverJoinRetryDelay);
      }
    }
  }

  Future<String?> _requestSharePin() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Enter receiver PIN'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: _pinInputFormatters(),
          maxLength: _pinLength,
          decoration: const InputDecoration(
            labelText: '4 digit PIN',
            counterText: '',
          ),
          onSubmitted: (value) {
            if (value.length == _pinLength) Navigator.of(context).pop(value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final pin = controller.text.trim();
              if (pin.length == _pinLength) Navigator.of(context).pop(pin);
            },
            child: const Text('Join'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _stopSharing() async {
    final moderatorExitAction = await _chooseModeratorExitAction();
    if (moderatorExitAction == null) return;

    setState(() {
      _busy = true;
      _status = 'Stopping screen share...';
    });
    try {
      if (moderatorExitAction == ModeratorExitAction.endAll) {
        await _kickAllOtherScreens();
      } else if (moderatorExitAction == ModeratorExitAction.transfer) {
        await _transferModeratorToNextScreen();
      }

      await _room?.localParticipant?.setScreenShareEnabled(false);
      await _disconnect();
      if (!mounted) return;
      setState(() {
        _codeController.clear();
        _connected = false;
        _sharing = false;
        _isModerator = false;
        _status = 'Screen sharing stopped.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _status =
            'Could not stop screen sharing. ${_friendlyErrorMessage(error)}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    await _room?.disconnect();
    await _room?.dispose();
    await _listener?.dispose();
    _room = null;
    _listener = null;
    _connected = false;
    _isModerator = false;
    _roomLocked = false;
    _manualDisplayShares = false;
    _pinRequired = true;
    _manualDisplaySyncing = false;
    _hiddenIdentities.clear();
    _hiddenIdentitiesBeforeFocus = null;
    _manualDisplayHandledIdentities.clear();
    _focusedIdentity = null;
    _largePreviewIdentity = null;
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _isModerator = _isLocalModerator(_room);
      _roomLocked = _roomLockedFromMetadata(_room?.metadata);
      _manualDisplayShares = _roomManualDisplaySharesFromMetadata(
        _room?.metadata,
      );
      _pinRequired = _roomPinRequiredFromMetadata(_room?.metadata);
    });
    unawaited(_syncManualDisplayGate());
  }

  void _handleClientControlMessage(DataReceivedEvent event) {
    if (event.topic != _moderationTopic) return;
    try {
      final data = jsonDecode(utf8.decode(event.data)) as Map<String, dynamic>;
      if (data['type'] != 'audio') return;
      final muted = data['muted'] as bool?;
      if (muted != false) return;
      unawaited(_unmuteLocalScreenAudio());
    } catch (_) {
      return;
    }
  }

  Future<void> _unmuteLocalScreenAudio() async {
    final room = _room;
    final participant = room?.localParticipant;
    if (room == null || participant == null) return;

    final publication = _firstLocalScreenAudioPublication(room);
    if (publication != null) {
      await publication.unmute(stopOnMute: false);
      if (!mounted) return;
      setState(() => _status = 'Screen audio unmuted by moderator.');
      return;
    }

    await participant.setScreenShareEnabled(true, captureScreenAudio: true);
    if (!mounted) return;
    setState(() => _status = 'Screen audio re-enabled by moderator.');
  }

  Future<ModeratorExitAction?> _chooseModeratorExitAction() async {
    if (!_isModerator) return ModeratorExitAction.normal;

    final screens = _otherScreenTracks(_room);
    if (screens.isEmpty) return ModeratorExitAction.normal;

    return showDialog<ModeratorExitAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End all screen shares?'),
        content: const Text(
          'You are the moderator. Do you want to end all other screen shares, or pass moderation to another active sharer?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(ModeratorExitAction.transfer),
            child: const Text('No, pass moderator'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(ModeratorExitAction.endAll),
            child: const Text('Yes, end all'),
          ),
        ],
      ),
    );
  }

  Future<void> _kickAllOtherScreens() async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    if (room == null || moderatorIdentity == null) return;

    final screens = _otherScreenTracks(room);
    await Future.wait(
      screens.map(
        (screen) => TokenService(widget.tokenEndpoint).kickParticipant(
          roomName: _roomName(_connectionCode),
          identity: screen.identity,
          moderatorIdentity: moderatorIdentity,
        ),
      ),
    );
  }

  Future<void> _transferModeratorToNextScreen() async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    if (room == null || moderatorIdentity == null) return;

    final screens = _otherScreenTracks(room);
    if (screens.isEmpty) return;

    await TokenService(widget.tokenEndpoint).transferModerator(
      roomName: _roomName(_connectionCode),
      fromIdentity: moderatorIdentity,
      toIdentity: screens.first.identity,
    );
  }

  Future<bool> _claimModeratorIfFirst(Room room) async {
    final hasModerator = room.remoteParticipants.values.any(
      _isModeratorParticipant,
    );
    if (hasModerator) return false;

    try {
      await room.localParticipant?.setMetadata(
        jsonEncode({
          'role': 'moderator',
          'startedAt': DateTime.now().toUtc().toIso8601String(),
        }),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _setLocalParticipantName(Room room, String name) async {
    try {
      await room.localParticipant?.setName(name);
    } catch (_) {
      return;
    }
  }

  Future<void> _setScreenVisible(String identity, bool visible) async {
    final room = _room;
    if (room == null) return;

    await _publishScreenVisibility(room, identity, visible);

    setState(() {
      _hiddenIdentitiesBeforeFocus = null;
      _focusedIdentity = null;
      if (visible) {
        _hiddenIdentities.remove(identity);
      } else {
        _hiddenIdentities.add(identity);
      }
      _manualDisplayHandledIdentities.add(identity);
    });
  }

  Future<void> _setScreenFocus(SharedScreenTrack screen, bool focused) async {
    final room = _room;
    if (room == null) return;

    final activeIdentitySet = _moderatorControlScreens(
      room,
    ).map((track) => track.identity).toSet();
    if (!activeIdentitySet.contains(screen.identity)) return;

    if (focused) {
      final snapshot =
          _hiddenIdentitiesBeforeFocus ?? Set.of(_hiddenIdentities);
      await Future.wait(
        activeIdentitySet.map(
          (identity) => _publishScreenVisibility(
            room,
            identity,
            identity == screen.identity,
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _hiddenIdentities
          ..removeAll(activeIdentitySet)
          ..addAll(
            activeIdentitySet.where((identity) => identity != screen.identity),
          );
        _hiddenIdentitiesBeforeFocus = snapshot;
        _focusedIdentity = screen.identity;
        _status = 'Focused on ${screen.label}.';
      });
      return;
    }

    final snapshot = _hiddenIdentitiesBeforeFocus ?? <String>{};
    await Future.wait(
      activeIdentitySet.map(
        (identity) => _publishScreenVisibility(
          room,
          identity,
          !snapshot.contains(identity),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _hiddenIdentities
        ..removeAll(activeIdentitySet)
        ..addAll(snapshot.where(activeIdentitySet.contains));
      _hiddenIdentitiesBeforeFocus = null;
      _focusedIdentity = null;
      _status = 'Restored previous screen visibility.';
    });
  }

  void _setLargePreview(SharedScreenTrack screen, bool expanded) {
    setState(() {
      _largePreviewIdentity = expanded ? screen.identity : null;
      _status = expanded
          ? 'Showing ${screen.label} in large preview.'
          : 'Showing all moderator previews.';
    });
  }

  Future<void> _syncManualDisplayGate() async {
    final room = _room;
    if (room == null ||
        !_isLocalModerator(room) ||
        !_manualDisplayShares ||
        _manualDisplaySyncing) {
      return;
    }

    final localIdentity = room.localParticipant?.identity;
    final screens = _moderatorControlScreens(room);
    final identitiesToHide = screens
        .map((screen) => screen.identity)
        .where(
          (identity) =>
              identity != localIdentity &&
              !_manualDisplayHandledIdentities.contains(identity),
        )
        .toList();
    if (identitiesToHide.isEmpty) return;

    _manualDisplaySyncing = true;
    try {
      await Future.wait(
        identitiesToHide.map(
          (identity) => _publishScreenVisibility(room, identity, false),
        ),
      );
      if (!mounted) return;
      setState(() {
        _hiddenIdentities.addAll(identitiesToHide);
        _manualDisplayHandledIdentities.addAll(identitiesToHide);
        _status = 'New shares are waiting for moderator approval.';
      });
    } finally {
      _manualDisplaySyncing = false;
    }
  }

  Future<void> _publishScreenVisibility(
    Room room,
    String identity,
    bool visible,
  ) async {
    await room.localParticipant?.publishData(
      utf8.encode(
        jsonEncode({
          'type': 'visibility',
          'identity': identity,
          'visible': visible,
        }),
      ),
      reliable: true,
      topic: _moderationTopic,
    );
  }

  Future<void> _setRoomLocked(bool locked) async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    if (room == null || moderatorIdentity == null) return;

    setState(() {
      _roomLocked = locked;
      _status = locked ? 'Shares Blocked.' : 'Shares Allowed.';
    });

    try {
      await TokenService(widget.tokenEndpoint).setRoomLocked(
        roomName: _roomName(_connectionCode),
        moderatorIdentity: moderatorIdentity,
        locked: locked,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _roomLocked = !locked;
        _status =
            'Could not update the room lock. ${_friendlyErrorMessage(error)}';
      });
    }
  }

  Future<void> _setManualDisplayShares(bool manualDisplay) async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    if (room == null || moderatorIdentity == null) return;

    setState(() {
      _manualDisplayShares = manualDisplay;
      if (manualDisplay) {
        final localIdentity = room.localParticipant?.identity;
        _manualDisplayHandledIdentities.addAll(
          _moderatorControlScreens(room)
              .map((screen) => screen.identity)
              .where((identity) => identity != localIdentity),
        );
      } else {
        _manualDisplayHandledIdentities.clear();
      }
      _status = manualDisplay
          ? 'New shares require moderator approval.'
          : 'New shares display automatically.';
    });

    try {
      await TokenService(widget.tokenEndpoint).setManualDisplayShares(
        roomName: _roomName(_connectionCode),
        moderatorIdentity: moderatorIdentity,
        manualDisplay: manualDisplay,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _manualDisplayShares = !manualDisplay;
        _status =
            'Could not update the display mode. ${_friendlyErrorMessage(error)}';
      });
    }
  }

  Future<void> _setPinRequired(bool pinRequired) async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    if (room == null || moderatorIdentity == null) return;

    setState(() {
      _pinRequired = pinRequired;
      _status = pinRequired
          ? 'PIN required for new shares.'
          : 'PIN disabled for new shares.';
    });

    try {
      await TokenService(widget.tokenEndpoint).setPinRequired(
        roomName: _roomName(_connectionCode),
        identity: moderatorIdentity,
        pinRequired: pinRequired,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pinRequired = !pinRequired;
        _status =
            'Could not update the PIN setting. ${_friendlyErrorMessage(error)}';
      });
    }
  }

  Future<void> _setScreenAudioMuted(
    SharedScreenTrack screen,
    bool muted,
  ) async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    final audioTrackSid = screen.audioTrackSid;
    if (room == null || moderatorIdentity == null || audioTrackSid == null) {
      return;
    }

    try {
      if (screen.isLocal) {
        final publication = _localScreenAudioPublication(room, audioTrackSid);
        if (publication == null) return;
        if (muted) {
          await publication.mute(stopOnMute: false);
        } else {
          await publication.unmute(stopOnMute: false);
        }
      } else if (muted) {
        await TokenService(widget.tokenEndpoint).setScreenAudioMuted(
          roomName: _roomName(_connectionCode),
          identity: screen.identity,
          moderatorIdentity: moderatorIdentity,
          trackSid: audioTrackSid,
          muted: true,
        );
      } else {
        await room.localParticipant?.publishData(
          utf8.encode(jsonEncode({'type': 'audio', 'muted': false})),
          reliable: true,
          destinationIdentities: [screen.identity],
          topic: _moderationTopic,
        );
      }
      if (!mounted) return;
      setState(() {
        _status = muted
            ? 'Screen audio muted.'
            : 'Requested screen audio unmute.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _status =
            'Could not update screen audio. ${_friendlyErrorMessage(error)}',
      );
    }
  }

  Future<void> _kickScreen(String identity) async {
    final room = _room;
    final moderatorIdentity = room?.localParticipant?.identity;
    if (room == null || moderatorIdentity == null) return;

    final confirmed = await _confirmKickScreen(identity);
    if (confirmed != true) return;

    setState(() => _status = 'Removing screen share...');
    try {
      await TokenService(widget.tokenEndpoint).kickParticipant(
        roomName: _roomName(_connectionCode),
        identity: identity,
        moderatorIdentity: moderatorIdentity,
      );
      if (!mounted) return;
      setState(() {
        _hiddenIdentities.remove(identity);
        if (_largePreviewIdentity == identity) {
          _largePreviewIdentity = null;
        }
        _status = 'Screen share removed.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _status =
            'Could not remove the screen share. ${_friendlyErrorMessage(error)}',
      );
    }
  }

  Future<bool?> _confirmKickScreen(String identity) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove screen share?'),
        content: Text('This will disconnect $identity from the room.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_connected) {
      return ClientConnectPage(
        codeController: _codeController,
        codeFocusNode: _codeFocusNode,
        busy: _busy,
        status: _status,
        onConnect: () => _startSharing(),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ReceiverBackground(),
          SafeArea(
            child: Stack(
              children: [
                const Positioned(
                  top: 18,
                  left: 16,
                  right: 16,
                  child: Center(child: ReceiverLogo(maxWidth: 180)),
                ),
                Positioned(
                  top: 90,
                  left: 16,
                  right: 16,
                  bottom: 168,
                  child: _isModerator && _sharing
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ModeratorControlsHeader(
                              roomLocked: _roomLocked,
                              manualDisplayShares: _manualDisplayShares,
                              pinRequired: _pinRequired,
                              onRoomLockedChanged: _setRoomLocked,
                              onManualDisplaySharesChanged:
                                  _setManualDisplayShares,
                              onPinRequiredChanged: _setPinRequired,
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: ModeratorPanel(
                                screens: _moderatorControlScreens(_room),
                                hiddenIdentities: _hiddenIdentities,
                                focusedIdentity: _focusedIdentity,
                                largePreviewIdentity: _largePreviewIdentity,
                                onVisibilityChanged: _setScreenVisible,
                                onFocusChanged: _setScreenFocus,
                                onLargePreviewChanged: _setLargePreview,
                                onAudioMutedChanged: _setScreenAudioMuted,
                                onKick: _kickScreen,
                              ),
                            ),
                          ],
                        )
                      : SharingStatusPanel(sharing: _sharing),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 24,
                  child: Center(
                    child: ClientSharingActionCard(
                      busy: _busy,
                      sharing: _sharing,
                      status: _status,
                      onStop: _stopSharing,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ClientConnectPage extends StatelessWidget {
  const ClientConnectPage({
    required this.codeController,
    required this.codeFocusNode,
    required this.busy,
    required this.status,
    required this.onConnect,
    super.key,
  });

  final TextEditingController codeController;
  final FocusNode codeFocusNode;
  final bool busy;
  final String? status;
  final Future<void> Function() onConnect;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ReceiverBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 700;
                final horizontalPadding = constraints.maxWidth < 900
                    ? 28.0
                    : 56.0;
                final availableWidth =
                    constraints.maxWidth - horizontalPadding * 2;
                final desktopCardWidth = constraints.maxWidth / 3;
                final cardWidth = constraints.maxWidth < 900
                    ? availableWidth
                    : desktopCardWidth.clamp(0.0, availableWidth);
                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: compact ? 22 : 36,
                  ),
                  child: Column(
                    children: [
                      const ReceiverLogo(),
                      const Spacer(flex: 2),
                      SizedBox(
                        width: cardWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: const Color(0xffe4e7ec),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 46,
                                offset: const Offset(0, 28),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: constraints.maxWidth < 900 ? 28 : 42,
                              vertical: compact ? 34 : 46,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Connect to the receiver to start screen sharing',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xff18181b),
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    height: 1.08,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Enter 6 character code',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xff5f5f6b),
                                    fontSize: 19,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                SizedBox(height: compact ? 28 : 38),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 540,
                                  ),
                                  child: ClientCodeInput(
                                    controller: codeController,
                                    focusNode: codeFocusNode,
                                    enabled: !busy,
                                    onSubmitted: onConnect,
                                  ),
                                ),
                                const SizedBox(height: 34),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 560,
                                  ),
                                  child: SizedBox(
                                    width: double.infinity,
                                    height: 64,
                                    child: FilledButton(
                                      onPressed: busy ? null : onConnect,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xff171719,
                                        ),
                                        foregroundColor: Colors.white,
                                        disabledBackgroundColor: const Color(
                                          0xff98a2b3,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      child: busy
                                          ? const SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.6,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text(
                                              'Connect',
                                              style: TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                                if (status != null) ...[
                                  const SizedBox(height: 22),
                                  Text(
                                    status!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xff667085),
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 3),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ClientCodeInput extends StatefulWidget {
  const ClientCodeInput({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final Future<void> Function() onSubmitted;

  @override
  State<ClientCodeInput> createState() => _ClientCodeInputState();
}

class _ClientCodeInputState extends State<ClientCodeInput> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    widget.focusNode.addListener(_refresh);
  }

  @override
  void didUpdateWidget(ClientCodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_refresh);
      widget.focusNode.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    widget.focusNode.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text.toUpperCase();
    final focusedIndex = widget.focusNode.hasFocus
        ? min(code.length, _codeLength - 1)
        : -1;

    return GestureDetector(
      onTap: widget.enabled ? widget.focusNode.requestFocus : null,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var index = 0; index < _codeLength; index += 1) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 0.76,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xfffafafa),
                        border: Border.all(
                          color: index == focusedIndex
                              ? const Color(0xff6275d7)
                              : const Color(0xffd7d7dc),
                          width: index == focusedIndex ? 3 : 1.4,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: index == focusedIndex
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xff6275d7,
                                  ).withValues(alpha: 0.22),
                                  blurRadius: 22,
                                  offset: const Offset(0, 10),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          index < code.length ? code[index] : '',
                          style: const TextStyle(
                            color: Color(0xff1f2937),
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Positioned.fill(
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              enabled: widget.enabled,
              autofocus: true,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: _codeInputFormatters(),
              maxLength: _codeLength,
              onSubmitted: (_) => widget.onSubmitted(),
              cursorColor: Colors.transparent,
              style: const TextStyle(color: Colors.transparent, fontSize: 1),
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
