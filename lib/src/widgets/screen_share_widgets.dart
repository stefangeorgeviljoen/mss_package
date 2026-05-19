part of '../../mss_package.dart';

class ScreenGrid extends StatelessWidget {
  const ScreenGrid({required this.tracks, super.key});

  final List<SharedScreenTrack> tracks;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final placements = _gridPlacementsFor(
          count: tracks.length,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        );
        return ClipRect(
          child: SizedBox.expand(
            child: Stack(
              children: [
                for (var index = 0; index < tracks.length; index += 1)
                  Positioned(
                    left: placements[index].left,
                    top: placements[index].top,
                    width: placements[index].width,
                    height: placements[index].height,
                    child: SharedScreenTile(track: tracks[index]),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class SharingStatusPanel extends StatelessWidget {
  const SharingStatusPanel({required this.sharing, super.key});

  final bool sharing;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xffe5e7eb), width: 2),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 34,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 44),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  sharing ? Icons.screen_share : Icons.desktop_windows,
                  size: 54,
                  color: const Color(0xff111827),
                ),
                const SizedBox(height: 18),
                Text(
                  sharing
                      ? 'Currently Sharing Content'
                      : 'Ready to Share Content',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xff111827),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ModeratorControlsHeader extends StatelessWidget {
  const ModeratorControlsHeader({
    required this.roomLocked,
    required this.manualDisplayShares,
    required this.pinRequired,
    required this.onRoomLockedChanged,
    required this.onManualDisplaySharesChanged,
    required this.onPinRequiredChanged,
    super.key,
  });

  final bool roomLocked;
  final bool manualDisplayShares;
  final bool pinRequired;
  final ValueChanged<bool> onRoomLockedChanged;
  final ValueChanged<bool> onManualDisplaySharesChanged;
  final ValueChanged<bool> onPinRequiredChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text(
          'Moderator Controls',
          style: TextStyle(
            color: Color(0xff6b7280),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 14,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.end,
              children: [
                ModeratorHeaderSwitch(
                  label: 'Disable Auto-Start Share',
                  value: manualDisplayShares,
                  onChanged: onManualDisplaySharesChanged,
                ),
                ModeratorHeaderSwitch(
                  label: 'Require PIN',
                  value: pinRequired,
                  onChanged: onPinRequiredChanged,
                ),
                ModeratorHeaderSwitch(
                  label: 'Allow others to join',
                  value: !roomLocked,
                  onChanged: (value) => onRoomLockedChanged(!value),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ModeratorHeaderSwitch extends StatelessWidget {
  const ModeratorHeaderSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xff374151), fontSize: 13),
        ),
        const SizedBox(width: 6),
        Switch(
          value: value,
          activeThumbColor: const Color(0xff111827),
          activeTrackColor: const Color(0xffd1d5db),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class ClientSharingActionCard extends StatelessWidget {
  const ClientSharingActionCard({
    required this.busy,
    required this.sharing,
    required this.status,
    required this.onStop,
    super.key,
  });

  final bool busy;
  final bool sharing;
  final String? status;
  final Future<void> Function() onStop;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 500),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xffe5e7eb), width: 2),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 34,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (status != null) ...[
                Text(
                  status!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xff374151),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              SizedBox(
                height: 58,
                child: FilledButton.icon(
                  onPressed: busy ? null : onStop,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffdc2626),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xfffca5a5),
                    disabledForegroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: const Icon(Icons.stop_screen_share),
                  label: const Text('Stop Sharing'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ModeratorPanel extends StatelessWidget {
  const ModeratorPanel({
    required this.screens,
    required this.hiddenIdentities,
    required this.focusedIdentity,
    required this.largePreviewIdentity,
    required this.onVisibilityChanged,
    required this.onFocusChanged,
    required this.onLargePreviewChanged,
    required this.onAudioMutedChanged,
    required this.onKick,
    super.key,
  });

  final List<SharedScreenTrack> screens;
  final Set<String> hiddenIdentities;
  final String? focusedIdentity;
  final String? largePreviewIdentity;
  final Future<void> Function(String identity, bool visible)
  onVisibilityChanged;
  final Future<void> Function(SharedScreenTrack screen, bool focused)
  onFocusChanged;
  final void Function(SharedScreenTrack screen, bool expanded)
  onLargePreviewChanged;
  final Future<void> Function(SharedScreenTrack screen, bool muted)
  onAudioMutedChanged;
  final Future<void> Function(String identity) onKick;

  @override
  Widget build(BuildContext context) {
    if (screens.isEmpty) {
      return const Center(
        child: Text(
          'No active screen shares yet.',
          style: TextStyle(color: Color(0xff6b7280), fontSize: 14),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        SharedScreenTrack? largePreviewScreen;
        for (final screen in screens) {
          if (screen.identity == largePreviewIdentity) {
            largePreviewScreen = screen;
            break;
          }
        }
        if (largePreviewScreen != null) {
          final screen = largePreviewScreen;
          final visible = !hiddenIdentities.contains(screen.identity);
          return ModeratorScreenTile(
            screen: screen,
            visible: visible,
            focused: focusedIdentity == screen.identity,
            largePreview: true,
            onVisibilityChanged: (value) =>
                onVisibilityChanged(screen.identity, value),
            onFocusChanged: (value) => onFocusChanged(screen, value),
            onLargePreviewChanged: (value) =>
                onLargePreviewChanged(screen, value),
            onAudioMutedChanged: (muted) => onAudioMutedChanged(screen, muted),
            onKick: screen.isLocal ? null : () => onKick(screen.identity),
          );
        }

        final width = constraints.maxWidth;
        final cols = width >= 1100
            ? 4
            : width >= 750
            ? 3
            : width >= 450
            ? 2
            : 1;
        const spacing = 10.0;
        final rows = (screens.length / cols).ceil();
        final itemWidth = (width - spacing * (cols - 1)) / cols;
        final desiredHeight = 42.0 + itemWidth * (9 / 16) + 58;
        final availableHeight =
            (constraints.maxHeight - spacing * (rows - 1)) / rows;
        final itemHeight = min(desiredHeight, availableHeight);
        final ratio = itemWidth / itemHeight;

        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: ratio,
          ),
          itemCount: screens.length,
          itemBuilder: (context, index) {
            final screen = screens[index];
            final visible = !hiddenIdentities.contains(screen.identity);
            final focused = focusedIdentity == screen.identity;
            return ModeratorScreenTile(
              screen: screen,
              visible: visible,
              focused: focused,
              largePreview: false,
              onVisibilityChanged: (value) =>
                  onVisibilityChanged(screen.identity, value),
              onFocusChanged: (value) => onFocusChanged(screen, value),
              onLargePreviewChanged: (value) =>
                  onLargePreviewChanged(screen, value),
              onAudioMutedChanged: (muted) =>
                  onAudioMutedChanged(screen, muted),
              onKick: screen.isLocal ? null : () => onKick(screen.identity),
            );
          },
        );
      },
    );
  }
}

class ModeratorScreenTile extends StatelessWidget {
  const ModeratorScreenTile({
    required this.screen,
    required this.visible,
    required this.focused,
    required this.largePreview,
    required this.onVisibilityChanged,
    required this.onFocusChanged,
    required this.onLargePreviewChanged,
    required this.onAudioMutedChanged,
    this.onKick,
    super.key,
  });

  final SharedScreenTrack screen;
  final bool visible;
  final bool focused;
  final bool largePreview;
  final ValueChanged<bool> onVisibilityChanged;
  final ValueChanged<bool> onFocusChanged;
  final ValueChanged<bool> onLargePreviewChanged;
  final ValueChanged<bool> onAudioMutedChanged;
  final VoidCallback? onKick;

  @override
  Widget build(BuildContext context) {
    const focusBlue = Color(0xff2563eb);
    const controlButtonConstraints = BoxConstraints.tightFor(
      width: 36,
      height: 36,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: focused ? const Color(0xffeff6ff) : Colors.white,
        border: Border.all(
          color: focused ? focusBlue : const Color(0xffe5e7eb),
          width: focused ? 4 : 1.5,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          if (focused)
            BoxShadow(
              color: focusBlue.withValues(alpha: 0.35),
              blurRadius: 30,
              spreadRadius: 2,
              offset: const Offset(0, 10),
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    screen.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xff111827),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (screen.isLocal)
                  const Text(
                    'You',
                    style: TextStyle(
                      color: Color(0xff6b7280),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: focused ? focusBlue : Colors.black,
                    width: focused ? 3 : 0,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(
                    color: Colors.black,
                    child: VideoTrackRenderer(
                      screen.videoTrack,
                      fit: VideoViewFit.contain,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Tooltip(
                  message: visible ? 'Hide this share' : 'Show this share',
                  child: Transform.scale(
                    scale: 0.82,
                    child: Switch(
                      value: visible,
                      activeThumbColor: const Color(0xff111827),
                      activeTrackColor: const Color(0xffd1d5db),
                      onChanged: onVisibilityChanged,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  constraints: controlButtonConstraints,
                  padding: EdgeInsets.zero,
                  tooltip: largePreview
                      ? 'Show all previews'
                      : 'Show larger preview',
                  onPressed: () => onLargePreviewChanged(!largePreview),
                  icon: Icon(
                    largePreview ? Icons.close_fullscreen : Icons.open_in_full,
                    color: largePreview
                        ? const Color(0xff2563eb)
                        : const Color(0xff111827),
                  ),
                ),
                IconButton(
                  constraints: controlButtonConstraints,
                  padding: EdgeInsets.zero,
                  tooltip: focused
                      ? 'Restore previous visibility'
                      : 'Focus this screen share',
                  onPressed: () => onFocusChanged(!focused),
                  icon: Icon(
                    focused
                        ? Icons.center_focus_strong
                        : Icons.center_focus_weak,
                    color: focused ? focusBlue : const Color(0xff111827),
                  ),
                ),
                IconButton(
                  constraints: controlButtonConstraints,
                  padding: EdgeInsets.zero,
                  tooltip: screen.hasAudio
                      ? (screen.audioMuted
                            ? 'Unmute screen audio'
                            : 'Mute screen audio')
                      : 'No screen audio',
                  onPressed: screen.hasAudio
                      ? () => onAudioMutedChanged(!screen.audioMuted)
                      : null,
                  icon: Icon(
                    !screen.hasAudio
                        ? Icons.volume_off
                        : screen.audioMuted
                        ? Icons.volume_off
                        : Icons.volume_up,
                    color: screen.hasAudio ? const Color(0xff111827) : null,
                  ),
                ),
                IconButton(
                  constraints: controlButtonConstraints,
                  padding: EdgeInsets.zero,
                  tooltip: screen.isLocal
                      ? 'This is your screen share'
                      : 'Remove screen share',
                  onPressed: onKick,
                  icon: const Icon(
                    Icons.person_remove,
                    color: Color(0xff111827),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SharedScreenTile extends StatelessWidget {
  const SharedScreenTile({required this.track, super.key});

  final SharedScreenTrack track;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          VideoTrackRenderer(track.videoTrack, fit: VideoViewFit.contain),
          Positioned(
            left: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  track.label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyReceiverState extends StatelessWidget {
  const _EmptyReceiverState({
    required this.status,
    required this.code,
    required this.connecting,
  });

  final String? status;
  final String code;
  final bool connecting;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ReceiverBackground(),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 620;
              final horizontalPadding = compact ? 28.0 : 56.0;
              final availableWidth =
                  constraints.maxWidth - horizontalPadding * 2;
              final desktopCardWidth = constraints.maxWidth / 3;
              final cardWidth = constraints.maxWidth < 900
                  ? availableWidth
                  : desktopCardWidth.clamp(0.0, availableWidth);
              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: compact ? 18 : 34,
                ),
                child: Column(
                  children: [
                    const ReceiverLogo(),
                    const Spacer(flex: 2),
                    ConstrainedBox(
                      constraints: BoxConstraints.tightFor(width: cardWidth),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xffd9dee7)),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 32,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 28 : 58,
                            vertical: compact ? 24 : 48,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Use this code to start sharing your screen to this receiver',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: const Color(0xff1f2937),
                                  fontSize: compact ? 22 : 28,
                                  fontWeight: FontWeight.w800,
                                  height: 1.18,
                                ),
                              ),
                              SizedBox(height: compact ? 24 : 38),
                              ReceiverCodeDisplay(code: code),
                              if (connecting || status != null) ...[
                                SizedBox(height: compact ? 18 : 28),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (connecting) ...[
                                      const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                    Flexible(
                                      child: Text(
                                        status ?? 'Connecting receiver...',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xff667085),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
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
    );
  }
}

class ReceiverBackground extends StatelessWidget {
  const ReceiverBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xfff0eff8),
            Color(0xffffffff),
            Color(0xfffbf0e8),
            Color(0xffe6e5f9),
          ],
          stops: [0.0, 0.34, 0.68, 1.0],
        ),
      ),
    );
  }
}

class ReceiverLogo extends StatelessWidget {
  const ReceiverLogo({this.maxWidth = 220, this.height = 68, super.key});

  final double maxWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Image.asset(
        'assets/images/dark_logo_row.png',
        package: 'mss_package',
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return SizedBox(
            height: height,
            child: const Center(
              child: Text(
                'mago',
                style: TextStyle(
                  color: Color(0xff111827),
                  fontSize: 46,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ReceiverCodeDisplay extends StatelessWidget {
  const ReceiverCodeDisplay({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawGap = (constraints.maxWidth * 0.026).clamp(6.0, 14.0);
        final rawBoxWidth =
            (constraints.maxWidth - (_codeLength - 1) * rawGap) / _codeLength;
        final boxWidth = rawBoxWidth.clamp(32.0, 104.0).toDouble();
        final gap =
            ((constraints.maxWidth - boxWidth * _codeLength) /
                    (_codeLength - 1))
                .clamp(4.0, rawGap)
                .toDouble();
        final fontSize = (boxWidth * 0.56).clamp(32.0, 58.0).toDouble();

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final entry in code.split('').indexed) ...[
              if (entry.$1 > 0) SizedBox(width: gap),
              Flexible(
                flex: 0,
                child: SizedBox(
                  width: boxWidth,
                  height: boxWidth * 1.18,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xfff8fafc),
                      border: Border.all(color: const Color(0xffd0d5dd)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: SelectableText(
                        entry.$2,
                        style: TextStyle(
                          color: const Color(0xff1d2939),
                          fontSize: fontSize,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
