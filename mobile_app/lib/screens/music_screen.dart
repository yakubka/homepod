import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../services/vesta_service.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final _service = VestaService.instance;
  Timer? _timer;
  Map<String, _Track>? _tracks;
  String? _selection;
  _Playback? _playback;
  String? _error;
  String? _commandError;
  bool _refreshing = false;
  bool _commandRunning = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh(loadCatalog: true));
    _timer = Timer.periodic(
      Duration(seconds: _service.refreshSeconds.clamp(1, 60).toInt()),
      (_) => unawaited(_refresh()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool loadCatalog = false}) async {
    if (_refreshing || _commandRunning || (_tracks == null && !loadCatalog)) {
      return;
    }
    setState(() => _refreshing = true);
    try {
      if (loadCatalog) {
        final catalog = await _service.fetchMusicTracks();
        if (!mounted) return;
        final tracks = _decodeTracks(catalog);
        final defaultId = catalog['default_track_id'] ?? catalog['default_id'];
        setState(() {
          _tracks = tracks;
          if (!tracks.containsKey(_selection)) {
            _selection = tracks.containsKey(defaultId)
                ? defaultId as String
                : tracks.keys.firstOrNull;
          }
        });
      }
      await _readStatus();
    } catch (error) {
      if (mounted) setState(() => _error = _service.musicErrorMessage(error));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _readStatus() async {
    final status = _Playback.fromJson(await _service.fetchMusicStatus());
    if (!mounted) return;
    setState(() {
      _playback = status;
      _error = null;
    });
  }

  Future<void> _send(Future<void> Function() command) async {
    if (_commandRunning ||
        _refreshing ||
        _error != null ||
        _playback == null) {
      return;
    }
    setState(() {
      _commandRunning = true;
      _commandError = null;
    });
    try {
      await command();
    } catch (error) {
      if (mounted) {
        setState(() => _commandError = _service.musicErrorMessage(error));
      }
    }
    try {
      if (mounted) await _readStatus();
    } catch (error) {
      if (mounted) setState(() => _error = _service.musicErrorMessage(error));
    } finally {
      if (mounted) setState(() => _commandRunning = false);
    }
  }

  Map<String, _Track> _decodeTracks(Map<String, dynamic> catalog) {
    final entries = catalog['tracks'];
    if (entries is! List) throw const FormatException('Missing tracks');
    final tracks = <String, _Track>{};
    for (final entry in entries) {
      if (entry is! Map) throw const FormatException('Invalid track');
      final id = entry['track_id'] ?? entry['id'];
      final name = entry['display_name'] ?? entry['name'];
      if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
        throw const FormatException('Invalid track');
      }
      tracks[id] = _Track(name, _seconds(entry['duration_seconds']),
          entry['audio_url'] as String?, entry['download_url'] as String?);
    }
    return tracks;
  }

  String? _saving;

  Future<void> _download(String id, _Track track) async {
    if (_saving != null || track.downloadUrl == null) return;
    setState(() => _saving = id);
    try {
      final bytes = await _service.downloadMusic(track.downloadUrl!);
      if (!mounted) return;
      final name = track.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save track',
        fileName: name.toLowerCase().endsWith('.mp3') ? name : '$name.mp3',
        bytes: bytes,
      );
      if (mounted && path != null) _message('Track saved');
    } catch (error) {
      if (mounted) _message('Download failed. ${_service.musicErrorMessage(error)}');
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _preview(_Track track) {
    try {
      final uri = _service.musicMediaUri(track.audioUrl!);
      final headers = _service.musicMediaHeaders;
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => _PhonePreview(track: track, uri: uri, headers: headers),
      );
    } catch (error) {
      _message(_service.musicErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _tracks;
    final selected = _selection;
    final status = _playback;
    final active = tracks?[status?.trackId];
    final ready = !_commandRunning && !_refreshing && _error == null && status != null;
    final playing = status?.state == 'playing';
    final same = selected != null && selected == status?.trackId;
    final pause = playing && same && status?.suspended != true;
    final duration = active?.durationSeconds;
    final elapsed = status?.positionSeconds;
    final issue = _error ?? _commandError ??
        (status?.hasError == true ? 'The Pi reported a playback error.' : null);
    final stateLabel = _error != null ? 'Unavailable'
        : status == null ? 'Connecting'
        : status.suspended ? 'Suspended'
        : status.pending ? 'Pending'
        : playing ? 'Playing'
        : status.state == 'paused' ? 'Paused' : 'Stopped';
    final primaryLabel = pause ? 'Pause' : !same && playing ? 'Play selected'
        : same && status?.state == 'paused' ? 'Resume' : 'Play';

    return SafeArea(child: RefreshIndicator(
      onRefresh: () => _refresh(loadCatalog: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text('Music', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xff32436d), Color(0xff182946), Color(0xff152d37)]),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xff415875)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.speaker_group_outlined, color: _mint, size: 21),
                SizedBox(width: 9), Expanded(child: Text('Classroom speaker', style: TextStyle(fontWeight: FontWeight.w600))),
              ]),
              const SizedBox(height: 18),
              Row(children: [
                const ExcludeSemantics(child: CustomPaint(size: Size.square(68), painter: _RecordArt())),
                const SizedBox(width: 16),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(playing && status?.suspended != true ? Icons.graphic_eq : Icons.circle,
                    size: playing ? 17 : 8, color: _mint),
                const SizedBox(width: 8), Text(stateLabel, style: const TextStyle(color: _mint)),
              ]),
              const SizedBox(height: 6),
              Text(active?.name ?? status?.trackId ?? 'No track playing',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                ])),
              ]),
              if (status?.suspended == true)
                const Padding(padding: EdgeInsets.only(top: 10), child: Text('Classroom audio has priority.')),
              const SizedBox(height: 18),
              LinearProgressIndicator(
                minHeight: 4, backgroundColor: Colors.white12, color: _mint,
                value: duration != null && duration > 0 && elapsed != null
                    ? (elapsed / duration).clamp(0.0, 1.0).toDouble() : 0,
              ),
              const SizedBox(height: 5),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_clock(elapsed)), Text(_clock(duration)),
              ]),
              if (!same && selected != null) ...[
                const SizedBox(height: 10), Text('Selected · ${tracks?[selected]?.name ?? selected}'),
              ],
              const SizedBox(height: 14),
              Wrap(spacing: 10, runSpacing: 8, children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _mint, foregroundColor: const Color(0xff102c2a)),
                  onPressed: ready && selected != null && status?.pending != true && status?.suspended != true
                      ? () => _send(pause ? _service.pauseMusic : () => _service.playMusic(selected)) : null,
                  icon: Icon(pause ? Icons.pause_rounded : Icons.play_arrow_rounded), label: Text(primaryLabel),
                ),
                OutlinedButton.icon(
                  onPressed: ready && (status?.state != 'stopped' || status?.pending == true || status?.suspended == true)
                      ? () => _send(_service.stopMusic) : null,
                  icon: const Icon(Icons.stop_rounded), label: const Text('Stop'),
                ),
                if (status?.suspended == true)
                  TextButton(onPressed: ready ? () => _send(_service.pauseMusic) : null, child: const Text('Keep paused')),
              ]),
            ]),
          ),
          if (issue != null) ListTile(contentPadding: EdgeInsets.zero, title: Text(issue),
            trailing: TextButton(onPressed: () => _refresh(loadCatalog: true), child: const Text('Retry'))),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Track library', style: Theme.of(context).textTheme.titleLarge)),
            if (tracks != null) Text('${tracks.length} tracks', style: const TextStyle(color: Colors.white60)),
          ]),
          const SizedBox(height: 10),
          if (tracks == null && _refreshing) const LinearProgressIndicator(),
          if (tracks?.isEmpty == true) const Text('No tracks in the Pi catalog. Pull down to refresh.'),
          for (final entry in tracks?.entries ?? const <MapEntry<String, _Track>>[])
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Material(
              color: selected == entry.key ? const Color(0xff173442) : const Color(0xff101f36),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: selected == entry.key ? const Color(0xff487c79) : Colors.white10)),
              child: ListTile(
                selected: selected == entry.key, selectedColor: _mint,
                onTap: () => setState(() => _selection = entry.key),
                leading: Icon(selected == entry.key ? Icons.check_circle : Icons.audiotrack_outlined),
                title: Text(entry.value.name), subtitle: Text(_clock(entry.value.durationSeconds)),
                trailing: _saving == entry.key ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : PopupMenuButton<String>(tooltip: 'Phone options for ${entry.value.name}',
                      onSelected: (action) {
                        if (action == 'preview') { _preview(entry.value); }
                        else { unawaited(_download(entry.key, entry.value)); }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'preview', enabled: entry.value.audioUrl != null, child: const Text('Preview on phone')),
                        PopupMenuItem(value: 'save', enabled: _saving == null && entry.value.downloadUrl != null, child: const Text('Download MP3')),
                      ]),
              ),
            )),
        ],
      ),
    ));
  }
}

class _RecordArt extends CustomPainter {
  const _RecordArt();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final paint = Paint()..color = const Color(0xff111d33);
    canvas.drawCircle(center, radius, paint);
    paint..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final fraction in [0.52, 0.65, 0.78, 0.91]) {
      final r = radius * fraction;
      paint.color = const Color(0xff394a64);
      canvas.drawCircle(center, r, paint);
      paint.color = const Color(0xff77969f);
      canvas.drawArc(Rect.fromCircle(center: center, radius: r), 3.5, 0.82, false, paint);
    }
    paint..style = PaintingStyle.fill..color = _mint;
    canvas.drawCircle(center, radius * 0.34, paint);
    paint.color = const Color(0xff213d4b);
    canvas.drawCircle(center, radius * 0.085, paint);
  }

  @override
  bool shouldRepaint(_RecordArt oldDelegate) => false;
}

const _mint = Color(0xff93e5ce);

String _clock(num? value) {
  if (value == null) return '–:––';
  final seconds = value.floor();
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

class _Track {
  const _Track(this.name, this.durationSeconds, this.audioUrl, this.downloadUrl);
  final String name;
  final num? durationSeconds;
  final String? audioUrl;
  final String? downloadUrl;
}

class _PhonePreview extends StatefulWidget {
  const _PhonePreview({required this.track, required this.uri, required this.headers});
  final _Track track;
  final Uri uri;
  final Map<String, String> headers;

  @override
  State<_PhonePreview> createState() => _PhonePreviewState();
}

class _PhonePreviewState extends State<_PhonePreview> {
  final player = AudioPlayer(useProxyForRequestHeaders: false);
  bool loading = false;
  bool loaded = false;
  String? error;

  Future<void> _toggle() async {
    if (loading) return;
    setState(() { loading = true; error = null; });
    try {
      if (player.playing && player.processingState != ProcessingState.completed) {
        await player.pause();
      } else {
        if (!loaded) {
          await player.setAudioSource(ProgressiveAudioSource(widget.uri, headers: widget.headers));
          loaded = true;
        }
        if (!mounted) return;
        if (player.processingState == ProcessingState.completed) await player.seek(Duration.zero);
        if (mounted) unawaited(player.play().catchError((Object e) => _failed()));
      }
    } catch (_) {
      _failed();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _failed() {
    if (mounted) setState(() { loaded = false; error = 'Preview failed. Check the Pi connection and room key.'; });
  }

  @override
  void dispose() {
    unawaited(player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 24), child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [Icon(Icons.phone_android, color: _mint), SizedBox(width: 8), Text('Phone preview')]),
        const SizedBox(height: 12),
        Text(widget.track.name, style: Theme.of(context).textTheme.headlineSmall),
        StreamBuilder<Duration>(stream: player.positionStream, builder: (_, snapshot) =>
          Text('${_clock(snapshot.data?.inSeconds ?? 0)} / ${_clock(widget.track.durationSeconds)}')),
        if (error != null) Text(error!),
        const SizedBox(height: 16),
        StreamBuilder<PlayerState>(stream: player.playerStateStream, builder: (_, snapshot) {
          final playing = snapshot.data?.playing == true && snapshot.data?.processingState != ProcessingState.completed;
          return FilledButton.icon(onPressed: loading ? null : _toggle,
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            label: Text(loading ? 'Loading…' : playing ? 'Pause preview' : 'Play on phone'));
        }),
      ],
    )),
  );
}
num? _seconds(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value : null;

class _Playback {
  _Playback.fromJson(Map<String, dynamic> response) {
    // These field names and envelope are provisional until verified on the Pi.
    final nested = response['music'];
    final data = nested is Map ? nested : response;
    final value = data['state'] ?? data['status'];
    if (value is! String || !['playing', 'paused', 'stopped'].contains(value)) {
      throw const FormatException('Unexpected playback state');
    }
    state = value;
    final current = data['current_track'] ?? data['selected_track'];
    final id =
        data['track_id'] ??
        data['current_track_id'] ?? data['selected_track_id'] ??
        (current is Map ? current['track_id'] ?? current['id'] : current);
    trackId = id is String && id.isNotEmpty ? id : null;
    final position =
        data['position_seconds'] ?? data['estimated_position_seconds'];
    positionSeconds = _seconds(position);
    pending = data['pending'] == true;
    suspended = data['suspended'] == true;
    final error = data['playback_error'] ?? data['error'];
    hasError = error != null && error != false && error != '';
  }

  late final String state;
  late final String? trackId;
  late final num? positionSeconds;
  late final bool pending;
  late final bool suspended;
  late final bool hasError;
}

