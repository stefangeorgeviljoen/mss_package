part of '../../mss_package.dart';

class HostPage extends StatefulWidget {
  const HostPage({
    required this.connectionCode,
    required this.tokenEndpoint,
    required this.initialManualDisplayShares,
    required this.initialPinRequired,
    super.key,
  });

  final String connectionCode;
  final String tokenEndpoint;
  final bool initialManualDisplayShares;
  final bool initialPinRequired;

  @override
  State<HostPage> createState() => _HostPageState();
}

class _HostPageState extends State<HostPage> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  final _hiddenIdentities = <String>{};
  late String _connectionCode;
  String? _status;
  bool _connecting = true;
  late bool _manualDisplayShares;
  late bool _pinRequired;
  bool _roomLocked = false;
  bool _hadVisibleScreens = false;
  bool _resetting = false;

  @override
  void initState() {
    super.initState();
    _connectionCode = widget.connectionCode;
    _manualDisplayShares = widget.initialManualDisplayShares;
    _pinRequired = widget.initialPinRequired;
    unawaited(_connect());
  }

  @override
  void dispose() {
    unawaited(_disconnect());
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() {
      _status = 'Connecting receiver...';
      _connecting = true;
    });

    try {
      final code = _connectionCode;
      final hostIdentity = 'host-${DateTime.now().millisecondsSinceEpoch}';
      final credentials = await TokenService(widget.tokenEndpoint).createToken(
        roomName: _roomName(code),
        identity: hostIdentity,
        displayName: 'Host $code',
      );

      final room = Room(
        roomOptions: const RoomOptions(adaptiveStream: false, dynacast: true),
      );
      final listener = room.createListener()
        ..on<ParticipantEvent>((_) => _refresh())
        ..on<DataReceivedEvent>(_handleModerationMessage)
        ..on<RoomMetadataChangedEvent>((event) {
          if (!mounted) return;
          setState(() {
            _roomLocked = _roomLockedFromMetadata(event.metadata);
            _pinRequired = _roomPinRequiredFromMetadata(event.metadata);
          });
        })
        ..on<RoomDisconnectedEvent>((event) {
          if (!mounted) return;
          setState(() => _status = 'Receiver disconnected.');
        });

      room.addListener(_refresh);
      await room.connect(credentials.liveKitUrl, credentials.token);
      await TokenService(widget.tokenEndpoint).setPinRequired(
        roomName: _roomName(code),
        identity: room.localParticipant?.identity ?? hostIdentity,
        pinRequired: _pinRequired,
      );
      await TokenService(widget.tokenEndpoint).setManualDisplayShares(
        roomName: _roomName(code),
        moderatorIdentity: room.localParticipant?.identity ?? hostIdentity,
        manualDisplay: _manualDisplayShares,
      );

      if (!mounted) {
        await listener.dispose();
        await room.dispose();
        return;
      }
      setState(() {
        _room = room;
        _listener = listener;
        _roomLocked = _roomLockedFromMetadata(room.metadata);
        _status = null;
        _connecting = false;
        _hadVisibleScreens = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status =
            'Could not connect the receiver. ${_friendlyErrorMessage(error)}';
        _connecting = false;
      });
    }
  }

  Future<void> _disconnect() async {
    final room = _room;
    final listener = _listener;
    _room = null;
    _listener = null;
    if (room != null) {
      room.removeListener(_refresh);
      await room.disconnect();
      await room.dispose();
    }
    await listener?.dispose();
  }

  void _refresh() {
    if (!mounted) return;

    final hasActiveScreens = _activeScreenTracks().isNotEmpty;
    if (hasActiveScreens) {
      setState(() => _hadVisibleScreens = true);
      return;
    }

    if (_hadVisibleScreens && !_resetting) {
      unawaited(_resetWithNewCode());
      return;
    }

    setState(() {});
  }

  Future<void> _resetWithNewCode() async {
    if (_resetting || !mounted) return;

    setState(() {
      _resetting = true;
      _connecting = true;
      _status = 'Preparing a new receiver code...';
    });

    await _disconnect();
    if (!mounted) return;

    setState(() {
      _connectionCode = _generateCode();
      _manualDisplayShares = widget.initialManualDisplayShares;
      _pinRequired = widget.initialPinRequired;
      _roomLocked = false;
      _hiddenIdentities.clear();
      _hadVisibleScreens = false;
      _resetting = false;
    });

    await _connect();
  }

  List<SharedScreenTrack> _activeScreenTracks() {
    return _screenTracks(_room);
  }

  void _handleModerationMessage(DataReceivedEvent event) {
    if (event.topic != _moderationTopic) return;
    final sender = event.participant;
    if (sender == null || !_isModeratorParticipant(sender)) return;

    try {
      final data = jsonDecode(utf8.decode(event.data)) as Map<String, dynamic>;
      if (data['type'] != 'visibility') return;
      final identity = data['identity'] as String?;
      final visible = data['visible'] as bool?;
      if (identity == null || visible == null) return;

      setState(() {
        if (visible) {
          _hiddenIdentities.remove(identity);
        } else {
          _hiddenIdentities.add(identity);
        }
      });
    } catch (_) {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTracks = _activeScreenTracks();
    final tracks = activeTracks
        .where((track) => !_hiddenIdentities.contains(track.identity))
        .take(_maxScreens)
        .toList();
    final hasActiveShares = activeTracks.isNotEmpty;

    return Scaffold(
      backgroundColor: hasActiveShares ? Colors.black : Colors.white,
      body: _connecting || !hasActiveShares
          ? _EmptyReceiverState(
              status: _status,
              code: _connectionCode,
              connecting: _connecting,
            )
          : Column(
              children: [
                HostShareCodePrompt(
                  code: _connectionCode,
                  pin: _pinForCode(_connectionCode),
                  pinRequired: _pinRequired,
                  roomLocked: _roomLocked,
                ),
                Expanded(
                  child: tracks.isEmpty
                      ? const Center(
                          child: Text(
                            'All active shares are hidden.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      : ScreenGrid(tracks: tracks),
                ),
              ],
            ),
    );
  }
}

class HostShareCodePrompt extends StatelessWidget {
  const HostShareCodePrompt({
    required this.code,
    required this.pin,
    required this.pinRequired,
    required this.roomLocked,
    super.key,
  });

  final String code;
  final String pin;
  final bool pinRequired;
  final bool roomLocked;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.black,
        border: Border(bottom: BorderSide(color: Color(0xff1f2937))),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: roomLocked
              ? const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Room locked',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: _HostShareInfoGroup(
                        label: 'Go to share.mago.io:',
                        value: code,
                      ),
                    ),
                    if (pinRequired) ...[
                      const SizedBox(width: 18),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _HostShareInfoGroup(label: 'Pin:', value: pin),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _HostShareInfoGroup extends StatelessWidget {
  const _HostShareInfoGroup({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        HostCodeBadge(code: value),
      ],
    );
  }
}

class HostCodeBadge extends StatelessWidget {
  const HostCodeBadge({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SelectableText(
          code,
          style: const TextStyle(
            color: Color(0xff111827),
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
