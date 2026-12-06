import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Client for the main VESTA backend (services/api/server.py, port 5050).
/// No longer talks to the old standalone /api/lighting mock contract.
class VestaService extends ChangeNotifier {
  VestaService._();

  static final VestaService instance = VestaService._();
  final _prefs = SharedPreferencesAsync();

  String ip = '';
  int port = 5050;
  String apiKey = '';
  int refreshSeconds = 5;
  bool autoReconnect = true;

  bool connected = false;
  bool checking = false;
  String? error;

  Map<String, dynamic>? sensorData;
  Map<String, dynamic>? lightingData;
  // The backend's replay mode uses simulated sensor readings.
  bool simulationMode = false;
  DateTime? lastUpdated;

  Timer? _timer;

  Future<void> initialize() async {
    ip = await _prefs.getString('vesta_ip') ?? '';
    // Older installations used port 8000 for the standalone mock server.
    final previousPort = await _prefs.getInt('vesta_port');
    port = previousPort ?? 5050;
    apiKey = await _prefs.getString('vesta_api_key') ?? '';
    refreshSeconds = await _prefs.getInt('vesta_refresh') ?? 5;
    autoReconnect = await _prefs.getBool('vesta_reconnect') ?? true;
    notifyListeners();
    _startPolling();
    if (ip.isNotEmpty) unawaited(checkConnection());
  }

  Future<void> saveSettings({
    required String newIp,
    required int newPort,
    required String newApiKey,
    required int newRefresh,
    required bool newAutoReconnect,
  }) async {
    _timer?.cancel();
    ip = newIp.trim();
    port = newPort;
    apiKey = newApiKey.trim();
    refreshSeconds = newRefresh;
    autoReconnect = newAutoReconnect;
    await _prefs.setString('vesta_ip', ip);
    await _prefs.setInt('vesta_port', port);
    await _prefs.setString('vesta_api_key', apiKey);
    await _prefs.setInt('vesta_refresh', refreshSeconds);
    await _prefs.setBool('vesta_reconnect', autoReconnect);
    connected = false;
    sensorData = null;
    lightingData = null;
    simulationMode = false;
    lastUpdated = null;
    error = null;
    notifyListeners();
    _startPolling();
    if (ip.isNotEmpty) await checkConnection();
  }

  Uri _url(String path) {
    if (ip.isEmpty) throw StateError('Configure backend IP in Settings');
    return Uri(scheme: 'http', host: ip, port: port, path: path);
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (apiKey.isNotEmpty) 'X-Room-Key': apiKey,
      };

  Future<Map<String, dynamic>> _request(
    String method,
    String path, [
    Map<String, dynamic>? payload,
  ]) async {
    final data = await _requestJson(method, path, payload);
    if (data['ok'] != true) {
      throw const FormatException('Backend did not return {"ok": true}');
    }
    return data;
  }

  Future<Map<String, dynamic>> fetchSafetyStatus() =>
      _requestJson('GET', '/safety/status', null);

  Future<Map<String, dynamic>> _requestJson(
    String method, String path, Map<String, dynamic>? payload,
  ) async {
    final uri = _url(path);
    final http.Response reply;
    if (method == 'GET') {
      reply = await http.get(uri, headers: _headers)
          .timeout(const Duration(seconds: 5));
    } else {
      reply = await http.post(uri, headers: _headers,
          body: jsonEncode(payload ?? <String, dynamic>{}))
          .timeout(const Duration(seconds: 5));
    }
    if (reply.statusCode == 401) {
      throw StateError('Invalid/missing API key. Check Settings.');
    }
    if (reply.statusCode < 200 || reply.statusCode >= 300) {
      throw StateError('$path HTTP ${reply.statusCode}: ${reply.body}');
    }
    final data = jsonDecode(reply.body);
    if (data is! Map<String, dynamic> || data['ok'] == false) {
      throw const FormatException('Invalid backend response');
    }
    return data;
  }

  Future<void> checkConnection() async {
    if (checking) return;
    if (ip.isEmpty) {
      connected = false;
      error = 'Backend IP is not configured';
      notifyListeners();
      return;
    }
    checking = true;
    notifyListeners();
    try {
      final status = await _request('GET', '/status');
      final lights = status['lights'];
      if (lights is! Map<String, dynamic> ||
          lights['zones'] is! Map<String, dynamic>) {
        throw const FormatException('Missing lights.zones in /status');
      }
      final zones = Map<String, dynamic>.from(lights['zones'] as Map);
      final overrides = status['overrides'] is Map
          ? Map<String, dynamic>.from(status['overrides'] as Map)
          : <String, dynamic>{};
      final remaining = status['override_seconds_remaining'] is Map
          ? Map<String, dynamic>.from(status['override_seconds_remaining'] as Map)
          : <String, dynamic>{};
      final manual = ['left', 'right']
          .any((zone) => overrides.containsKey(zone));
      // All bundled replay drivers share VESTA_MODE (including the camera).
      simulationMode = lights['real'] == false;
      lightingData = {
        'automatic': !manual,
        'on': ['left', 'right']
            .every((z) => (zones[z] as num? ?? 0) > 0),
        'zones': zones,
        if (lights['colors'] is Map) 'colors': lights['colors'],
        'real': lights['real'] == true,
        'override_seconds_remaining': remaining,
      };
      connected = true;
      lastUpdated = DateTime.now();
      error = null;
      // A failed sensor request must never disconnect the lighting UI.
      sensorData = null;
      try {
        final sensors = await _request('GET', '/sensors');
        if (sensors['sensor'] is Map) {
          sensorData = Map<String, dynamic>.from(sensors['sensor'] as Map);
        }
      } catch (_) {
        // Sensor unavailable: show '--', not invented 0 or old values.
      }
    } catch (e) {
      connected = false;
      lightingData = null;
      sensorData = null;
      simulationMode = false;
      error = e.toString();
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<void> _command(String path, Map<String, dynamic> payload) async {
    final response = await _request('POST', path, payload);
    // Some command handlers nest execution details inside the response.
    if (response['success'] == false) {
      throw StateError('Backend rejected lighting command');
    }
    await checkConnection();
  }

  /// Automatic means removing all active manual overrides.
  /// Manual holds the current two zone values for override.ttl seconds (default 600).
  Future<void> setLightingMode(bool automatic) {
    return _command(automatic ? '/lights/auto' : '/lights/manual', {});
  }

  /// 'All lights' uses the backend's existing voice/command intent router.
  Future<void> setSmartBulb(bool on) {
    return _command('/command', {
      'intent': on ? 'lights_on' : 'lights_off',
      'params': {'source': 'app'},
    });
  }

  Future<void> setZoneColor(String zone, String hex) {
    if (zone != 'left' && zone != 'right') {
      throw ArgumentError.value(zone, 'zone', 'Unknown lighting zone');
    }
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
      throw ArgumentError.value(hex, 'hex', 'Expected #RRGGBB');
    }
    return _command('/lights/color', {
      'zone': zone,
      'color': hex.toUpperCase(),
      'source': 'app',
    });
  }

  Future<void> setZoneBrightness(String zone, int brightness) {
    if (!['left', 'right'].contains(zone)) {
      throw ArgumentError.value(zone, 'zone', 'Unknown lighting zone');
    }
    if (brightness < 0 || brightness > 100) {
      throw RangeError.range(brightness, 0, 100, 'brightness');
    }
    return _command('/lights/zone', {
      'zone': zone,
      'brightness': brightness,
      'source': 'app',
    });
  }



  Future<Map<String, dynamic>> fetchMusicTracks() =>
      _musicRequest('GET', '/music/tracks');

  Future<Map<String, dynamic>> fetchMusicStatus() =>
      _musicRequest('GET', '/music/status');

  Uri musicMediaUri(String url) {
    final base = _url('/');
    final uri = base.resolve(url);
    if (uri.origin != base.origin || uri.userInfo.isNotEmpty ||
        !uri.path.startsWith('/music/audio/')) {
      throw const FormatException('Invalid music URL');
    }
    return uri;
  }

  Map<String, String> get musicMediaHeaders {
    if (apiKey.isEmpty) {
      throw const _MusicRequestException('Set the room key in Settings.');
    }
    return {'X-Room-Key': apiKey};
  }

  Future<Uint8List> downloadMusic(String url) async {
    final client = http.Client();
    try {
      final request = http.Request('GET', musicMediaUri(url))
        ..followRedirects = false
        ..headers.addAll(musicMediaHeaders);
      final response = await client.send(request).timeout(const Duration(seconds: 10));
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const _MusicRequestException('Check the room key in Settings.');
      }
      if (response.statusCode != 200 ||
          response.headers['content-type']?.split(';').first.trim() != 'audio/mpeg') {
        throw const _MusicRequestException('The Pi could not return this MP3.');
      }
      final chunks = response.stream.timeout(const Duration(seconds: 15));
      return await http.ByteStream(chunks).toBytes();
    } finally {
      client.close();
    }
  }

  Future<void> playMusic(String trackId) async {
    await _musicRequest('POST', '/music/play', {'track_id': trackId});
  }

  Future<void> pauseMusic() async {
    await _musicRequest('POST', '/music/pause', {});
  }

  Future<void> stopMusic() async {
    await _musicRequest('POST', '/music/stop', {});
  }

  String musicErrorMessage(Object error) {
    if (error is _MusicRequestException) return error.message;
    if (error is FormatException) {
      return 'Unexpected music response. Check the Pi backend version.';
    }
    return 'Music player unavailable. Check the Pi and tap Retry.';
  }

  Future<Map<String, dynamic>> _musicRequest(
    String method,
    String path, [
    Map<String, dynamic>? payload,
  ]) async {
    if (ip.isEmpty || apiKey.isEmpty) {
      throw const _MusicRequestException(
        'Set the Pi IP, port, and room key in Settings.',
      );
    }
    try {
      return await _requestJson(method, path, payload);
    } on TimeoutException {
      throw const _MusicRequestException(
        'Pi did not respond. Check Wi-Fi and tap Retry.',
      );
    } on StateError catch (error) {
      if (error.message == 'Invalid/missing API key. Check Settings.') {
        throw const _MusicRequestException('Check the room key in Settings.');
      }
      throw const _MusicRequestException(
        'Music player unavailable. Check the Pi and tap Retry.',
      );
    } on FormatException {
      throw const _MusicRequestException(
        'Unexpected music response. Check the Pi backend version.',
      );
    } on Exception {
      throw const _MusicRequestException(
        'Cannot reach the Pi. Check Wi-Fi and the address in Settings.',
      );
    }
  }

  Future<int> fetchFanPower() async {
    final data = await _request('GET', '/fan/status');
    final fan = data['fan'];
    final power = fan is Map ? fan['power'] : null;
    if (power is! int || power < 0 || power > 100 ||
        fan['on'] != (power > 0)) {
      throw const FormatException('Invalid fan status');
    }
    return power;
  }

  Future<void> setFanPower(int power) async {
    if (power < 0 || power > 100) throw RangeError.range(power, 0, 100);
    final reply = await _request('POST', '/fan/control', {
      'on': power > 0,
      'power': power,
      'source': 'app',
    });
    if (reply['success'] == false) throw StateError('Fan command rejected');
  }

  Future<String> fetchDoorState() async {
    final result = await _request('GET', '/doors/status');
    final door = result['door'];
    final state = door is Map ? door['state'] : null;
    if (state is! String ||
        !const {'open', 'closed', 'opening', 'closing', 'unknown'}.contains(state)) {
      throw const FormatException('Invalid door state');
    }
    return state;
  }

  Future<void> sendDoorCommand(String action) async {
    if (action != 'open' && action != 'close') {
      throw ArgumentError.value(action, 'action');
    }
    final reply = await _request('POST', '/doors/control', {
      'action': action,
      'source': 'app',
    });
    if (reply['success'] == false) throw StateError('Door command rejected');
  }

  Future<void> sendAnnouncement(String message) async {
    final response = await _request('POST', '/announcements', {'message': message});
    if (response['success'] == false) {
      throw StateError('Backend rejected the announcement');
    }
  }

  // Curtain API contract (to be implemented on the Raspberry Pi):
  // GET /curtains/status -> {"ok":true,"curtain":{"state":"closed","position":0}}
  // POST /curtains/control -> {"action":"open|close|stop","source":"app"}
  // Position is optional; when supplied, 0 = fully closed and 100 = fully open.
  // These requests remain separate from the existing lighting polling logic.
  Future<Map<String, dynamic>> fetchCurtainStatus() async {
    final response = await _request('GET', '/curtains/status');
    final curtain = response['curtain'];
    if (curtain is! Map) {
      throw const FormatException('Missing curtain object in status response');
    }

    final state = curtain['state'];
    if (state is! String || state.trim().isEmpty) {
      throw const FormatException('Missing curtain.state');
    }

    final position = curtain['position'];
    if (position != null &&
        (position is! num ||
            !position.isFinite ||
            position < 0 ||
            position > 100)) {
      throw const FormatException('curtain.position must be 0 to 100');
    }

    return {
      'state': state.trim().toLowerCase(),
      'position': position == null ? null : (position as num).toDouble(),
    };
  }

  Future<void> sendCurtainCommand(String action) async {
    if (!['open', 'close', 'stop'].contains(action)) {
      throw ArgumentError.value(action, 'action', 'Invalid curtain action');
    }
    final response = await _request('POST', '/curtains/control', {
      'action': action,
      'source': 'app',
    });
    if (response['success'] == false) {
      throw StateError('Backend rejected curtain command');
    }
    // A successful HTTP response acknowledges the command; actual motion is
    // determined by subsequent GET /curtains/status responses.
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: refreshSeconds), (_) {
      if (ip.isNotEmpty && (connected || autoReconnect)) {
        unawaited(checkConnection());
      }
    });
  }
}

class _MusicRequestException implements Exception {
  const _MusicRequestException(this.message);

  final String message;
}
