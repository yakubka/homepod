import 'dart:async';

import 'package:flutter/material.dart';
import 'screens/settings_screen.dart';
import 'screens/music_screen.dart';
import 'services/vesta_service.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await VestaService.instance.initialize();


  runApp(const HomePodApp());
}

class HomePodApp extends StatelessWidget {
  const HomePodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'HomePod',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF071329),
        useMaterial3: true,
      ),
      home: const MainScreen(),
    );
  }
}
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int currentIndex = 0;

  final screens = const [
    HomeScreen(),
    DeviceControlScreen(),
    MusicScreen(),
    SensorScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: screens[currentIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF101D35),
        selectedItemColor: const Color(0xFF4CC9FF),
        unselectedItemColor: Colors.white54,

        onTap: (index) {
          setState(() {
            currentIndex = index;
          });
        },

        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.tune),
            label: 'Controls',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.music_note),
            label: 'Music',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.sensors),
            label: 'Sensors',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

// Reads numeric values from the currently configured sensor API (mock or real).
// Missing/offline data is displayed as unavailable, not as a fake reading.
String sensorDisplay(VestaService service, String field, String unit) {
  if (!service.connected) return '--';
  final value = service.sensorData?[field];
  if (value is! num || !value.isFinite) return '--';
  return '$value$unit';
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const Color backgroundColor = Color(0xFF08111F);
    const Color cardColor = Color(0xFF111D2E);
    final service = VestaService.instance;

    return AnimatedBuilder(
      animation: service,
      builder: (context, _) => Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CLASS POD',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Smart Lecture Room',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: (service.connected ? Colors.green : Colors.grey)
                          .withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          color: service.connected
                              ? Colors.greenAccent
                              : Colors.grey,
                          size: 9,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          service.checking
                              ? 'Checking...'
                              : service.connected ? 'Connected' : 'Offline',
                          style: TextStyle(
                            color: service.connected
                                ? Colors.greenAccent
                                : Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              const Text(
                'Classroom Overview',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),
              if (service.connected && service.simulationMode)
                const Text(
                  'REPLAY MODE · Simulated sensor readings',
                  style: TextStyle(fontSize: 11, color: Colors.amberAccent),
                ),
              const SizedBox(height: 14),

              // Overview Cards
              Row(
                children: [
                  Expanded(
                    child: _buildInfoCard(
                      icon: Icons.thermostat_rounded,
                      title: 'Temperature',
                      value: sensorDisplay(service, 'temperature', '°C'),
                      unit: 'Room',
                      iconColor: Colors.orangeAccent,
                      cardColor: cardColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInfoCard(
                      icon: Icons.water_drop_rounded,
                      title: 'Humidity',
                      value: sensorDisplay(service, 'humidity', '%'),
                      unit: 'Normal',
                      iconColor: Colors.lightBlueAccent,
                      cardColor: cardColor,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),
              // System Status
              const Text(
                'System Status',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 14),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    _SystemStatusRow(
                      icon: Icons.memory_rounded,
                      name: 'Sensor API',
                      status: service.connected && service.sensorData != null
                          ? 'Online' : 'Unavailable',
                    ),
                    const Divider(color: Colors.white10, height: 25),
                    _SystemStatusRow(
                      icon: Icons.sensors_rounded,
                      name: 'Temperature / Humidity',
                      status: service.connected &&
                              service.sensorData?['temperature'] is num &&
                              service.sensorData?['humidity'] is num
                          ? 'Available' : 'Unavailable',
                    ),
                    const Divider(color: Colors.white10, height: 25),
                    _SystemStatusRow(
                      icon: Icons.wifi_rounded,
                      name: 'API Connection',
                      status: service.checking
                          ? 'Checking' : service.connected
                              ? 'Connected' : 'Disconnected',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
    required String unit,
    required Color iconColor,
    required Color cardColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: iconColor,
            size: 25,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            unit,
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

}

class _SystemStatusRow extends StatelessWidget {
  final IconData icon;
  final String name;
  final String status;

  const _SystemStatusRow({
    required this.icon,
    required this.name,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final ok = status == 'Online' ||
        status == 'Connected' || status == 'Available';
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: const Color(0xFF4DA3FF).withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: const Color(0xFF4DA3FF),
            size: 20,
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Text(
            name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Icon(
          Icons.circle,
          color: ok ? Colors.greenAccent : Colors.grey,
          size: 8,
        ),
        const SizedBox(width: 6),
        Text(
          status,
          style: TextStyle(
            color: ok ? Colors.greenAccent : Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
class DeviceControlScreen extends StatefulWidget {
  const DeviceControlScreen({super.key});

  @override
  State<DeviceControlScreen> createState() =>
      _DeviceControlScreenState();
}

class _DeviceControlScreenState extends State<DeviceControlScreen> {
  bool automaticMode = true;
  bool smartBulb = true;

  double leftBrightness = 70;
  double rightBrightness = 65;

  // These are initial UI values, NOT verified hardware readings.
  // Confirmed values are retained for rollback if POST fails.
  double _confirmedLeftBrightness = 70;
  double _confirmedRightBrightness = 65;

  bool _lightingBusy = false;
  bool _hasLiveLighting = false;

  @override
  void initState() {
    super.initState();
    VestaService.instance.addListener(_syncLighting);
    _syncLighting();
  }

  @override
  void dispose() {
    VestaService.instance.removeListener(_syncLighting);
    super.dispose();
  }

  void _syncLighting() {
    if (_lightingBusy || !mounted) return;
    final lighting = VestaService.instance.lightingData;
    if (lighting == null) {
      if (_hasLiveLighting) setState(() => _hasLiveLighting = false);
      return;
    }
    final zones = lighting['zones'];
    if (zones is! Map) return;
    setState(() {
      _hasLiveLighting = true;
      automaticMode = lighting['automatic'] == true;
      smartBulb = lighting['on'] == true;
      leftBrightness = (zones['left'] as num? ?? 0).toDouble();
      rightBrightness = (zones['right'] as num? ?? 0).toDouble();
      _confirmedLeftBrightness = leftBrightness;
      _confirmedRightBrightness = rightBrightness;
    });
  }
  String? _lightingFeedback;
  bool _lightingError = false;

  Future<void> _sendLighting({
    required Future<void> Function() request,
    VoidCallback? onSuccess,
    VoidCallback? onFailure,
    required String successMessage,
  }) async {
    if (_lightingBusy) return;

    setState(() {
      _lightingBusy = true;
      _lightingFeedback = 'Sending lighting command...';
      _lightingError = false;
    });

    try {
      await request();
      if (!mounted) return;
      setState(() {
        onSuccess?.call();
        _lightingFeedback = successMessage;
        _lightingError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        onFailure?.call();
        _lightingFeedback = 'Command failed: $e';
        _lightingError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _lightingBusy = false);
        // Do not immediately overwrite optimistic UI with stale pre-tick values.
        // VESTA applies accepted commands on its next engine tick.
      }
    }
  }

  Future<void> _sendZoneBrightness(String zone, double value) async {
    await _sendLighting(
      request: () => VestaService.instance.setZoneBrightness(
        zone,
        value.round(),
      ),
      onSuccess: () {
        switch (zone) {
          case 'left':
            _confirmedLeftBrightness = value;
            break;
          case 'right':
            _confirmedRightBrightness = value;
            break;
        }
      },
      onFailure: () {
        switch (zone) {
          case 'left':
            leftBrightness = _confirmedLeftBrightness;
            break;
          case 'right':
            rightBrightness = _confirmedRightBrightness;
            break;
        }
      },
      successMessage: 'Brightness command sent: ${zone == 'left' ? 'First Zone' : 'Second Zone'} = ${value.round()}%',
    );
  }

  bool _sendingAnnouncement = false;

  Future<void> _sendAnnouncement() async {
    if (_sendingAnnouncement) return;
    final message = selectedAnnouncement;
    setState(() => _sendingAnnouncement = true);
    String feedback;
    try {
      await VestaService.instance.sendAnnouncement(message);
      feedback = 'Announcement accepted: $message';
    } on TimeoutException {
      feedback = 'No reply from VESTA. Playback is unconfirmed.';
    } catch (error) {
      feedback = 'Announcement unconfirmed: $error';
    }
    if (!mounted) return;
    setState(() => _sendingAnnouncement = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(feedback)));
  }

  String selectedAnnouncement = 'Class will begin shortly';

  final List<String> announcements = [
    'Class will begin shortly',
    'Please take your seats',
    'Please keep the classroom quiet',
    'Class has ended',
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Classroom Controls',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Manual and automatic classroom control',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF111D2E),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Lighting API: /lights/zone · /lights/auto',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _lightingFeedback ??
                        (VestaService.instance.ip.isEmpty
                            ? 'Configure backend IP and key in Settings first.'
                            : _hasLiveLighting
                                ? 'Backend lighting state (simulation in replay mode).'
                                : 'Waiting for live backend lighting status.'),
                    style: TextStyle(
                      fontSize: 12,
                      color: _lightingError
                          ? Colors.redAccent
                          : Colors.white70,
                    ),
                  ),
                  if (_lightingBusy) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 25),

            // LIGHTING MODE
            _sectionTitle('Lighting Mode'),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Automatic Lighting',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  automaticMode
                      ? 'VESTA rule engine controls lighting'
                      : 'Manual override (expires after 10 minutes by default)',
                  style: const TextStyle(
                    color: Colors.white54,
                  ),
                ),
                value: automaticMode,
                onChanged: (_lightingBusy || !_hasLiveLighting)
                    ? null
                    : (value) => _sendLighting(
                          request: () => VestaService.instance
                              .setLightingMode(value),
                          onSuccess: () => automaticMode = value,
                          successMessage: value
                              ? 'Automatic mode requested; overrides released.'
                              : 'Manual override requested (10-minute default).',
                        ),
              ),
            ),

            const SizedBox(height: 20),

            // SMART BULB
            _sectionTitle('All Room Lights'),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Row(
                children: [
                  const Icon(
                    Icons.lightbulb_outline,
                    color: Color(0xFF4CC9FF),
                    size: 28,
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'Both Classroom Lights',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Switch(
                    value: smartBulb,
                    onChanged: (_lightingBusy || automaticMode || !_hasLiveLighting)
                        ? null
                        : (value) => _sendLighting(
                              request: () => VestaService.instance
                                  .setSmartBulb(value),
                              onSuccess: () => smartBulb = value,
                              successMessage: value
                                  ? 'Light ON command accepted.'
                                  : 'Light OFF command accepted.',
                            ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // ZONE LIGHTING
            _sectionTitle('Zone Brightness'),

            const SizedBox(height: 12),

            _brightnessControl(
              'First Zone',
              'left',
              leftBrightness,
              (value) {
                setState(() {
                  leftBrightness = value;
                });
              },
              (value) => _sendZoneBrightness('left', value),
            ),

            _brightnessControl(
              'Second Zone',
              'right',
              rightBrightness,
              (value) {
                setState(() {
                  rightBrightness = value;
                });
              },
              (value) => _sendZoneBrightness('right', value),
            ),

            const SizedBox(height: 25),

            // CURTAIN CONTROL (isolated from existing lighting controls)
            _FanControlCard(key: ValueKey([
              VestaService.instance.ip,
              VestaService.instance.port,
              VestaService.instance.apiKey,
            ].join('|'))),
            const SizedBox(height: 25),
            const CurtainControlCard(),
            const SizedBox(height: 25),
            const DoorControlCard(),

            const SizedBox(height: 25),

            // ANNOUNCEMENTS
            _sectionTitle('Announcements'),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedAnnouncement,
                    decoration: const InputDecoration(
                      labelText: 'Predefined Message',
                      border: OutlineInputBorder(),
                    ),
                    items: announcements.map((message) {
                      return DropdownMenuItem(
                        value: message,
                        child: Text(message),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          selectedAnnouncement = value;
                        });
                      }
                    },
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.campaign_outlined),
                      label: Text(_sendingAnnouncement ? 'Sending…' : 'Send Announcement'),
                      onPressed: _sendingAnnouncement ? null : _sendAnnouncement,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  static const _bulbColors = {
    'White': '#FFFFFF',
    'Warm white': '#FFD6A5',
    'Red': '#FF0000',
    'Green': '#00FF00',
    'Blue': '#0000FF',
    'Purple': '#800080',
  };

  Widget _colorControl(String zone, String title) {
    final lighting = VestaService.instance.lightingData;
    final colors = lighting?['colors'];
    final reported = colors is Map ? colors[zone] : null;
    final enabled = lighting != null && !automaticMode && !_lightingBusy;
    return Wrap(
      spacing: 8,
      alignment: WrapAlignment.start,
      children: [
        for (final option in _bulbColors.entries)
          ChoiceChip(
            label: Text(option.key),
            selected: reported is String && reported.toUpperCase() == option.value,
            onSelected: enabled
                ? (_) => _sendLighting(
                      request: () => VestaService.instance.setZoneColor(zone, option.value),
                      successMessage: '$title: ${option.key} command accepted.',
                    )
                : null,
          ),
      ],
    );
  }

  Widget _brightnessControl(
    String title,
    String zone,
    double value,
    ValueChanged<double> onChanged,
    ValueChanged<double> onChangeEnd,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${value.round()}%',
                style: const TextStyle(
                  color: Color(0xFF4CC9FF),
                ),
              ),
            ],
          ),

          Slider(
            value: value,
            min: 0,
            max: 100,
            onChanged: (automaticMode || _lightingBusy || !_hasLiveLighting)
                ? null
                : onChanged,
            onChangeEnd: (automaticMode || _lightingBusy || !_hasLiveLighting)
                ? null
                : onChangeEnd,
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Bulb color'),
          ),
          _colorControl(zone, title),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: const Color(0xFF111D2E),
      borderRadius: BorderRadius.circular(18),
    );
  }
}


// Curtain control lives on the existing Controls tab. No new screen/router needed.
class _FanControlCard extends StatefulWidget {
  const _FanControlCard({required super.key});

  @override
  State<_FanControlCard> createState() => _FanControlCardState();
}

class _FanControlCardState extends State<_FanControlCard> {
  Timer? _timer;
  int? _power;
  int? _draft;
  int _resumePower = 50;
  int _revision = 0;
  bool _reading = false;
  bool _sending = false;
  bool _unavailable = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_reading || _sending || _draft != null) return;
    final revision = _revision;
    _reading = true;
    try {
      final power = await VestaService.instance.fetchFanPower();
      if (!mounted || revision != _revision || _draft != null) return;
      setState(() {
        _power = power;
        if (power > 0) _resumePower = power;
        _unavailable = false;
      });
    } catch (_) {
      if (mounted && revision == _revision && _draft == null) {
        setState(() {
          _power = null;
          _unavailable = true;
        });
      }
    } finally {
      _reading = false;
    }
  }

  Future<void> _send(int power) async {
    if (_sending || _power == null) return;
    _revision++;
    setState(() {
      _draft = null;
      _sending = true;
      _message = 'Sending…';
    });
    try {
      await VestaService.instance.setFanPower(power);
      if (mounted) setState(() => _message = 'Command accepted');
    } catch (_) {
      if (mounted) setState(() => _message = 'Command unconfirmed');
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _power = null;
        });
        await _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _power != null && !_sending;
    final shown = _draft ?? _power;
    final status = _power == null
        ? (_unavailable ? 'Unavailable' : 'Checking status…')
        : (_power == 0 ? 'Off' : 'On');
    return Card(
      color: const Color(0xFF111D2E),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Classroom Fan'),
            subtitle: Text(status),
            value: (_power ?? 0) > 0,
            onChanged: enabled && _draft == null
                ? (on) => _send(on ? _resumePower : 0)
                : null,
          ),
          Text(shown == null ? 'Power: —' : 'Power: $shown%'),
          Slider(
            value: (shown ?? 0).toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            onChanged: enabled
                ? (value) => setState(() => _draft = value.round())
                : null,
            onChangeEnd: enabled ? (value) => _send(value.round()) : null,
          ),
          if (_message != null) Text(_message!),
        ]),
      ),
    );
  }
}

class DoorControlCard extends StatefulWidget {
  const DoorControlCard({super.key});

  @override
  State<DoorControlCard> createState() => _DoorControlCardState();
}

class _DoorControlCardState extends State<DoorControlCard> {
  String _state = 'unknown';
  String? _feedback;
  String? _statusError;
  bool _reading = false;
  bool _sending = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_reading || _sending) return;
    setState(() => _reading = true);
    try {
      final state = await VestaService.instance.fetchDoorState();
      if (mounted) setState(() {
        _state = state;
        _statusError = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        _state = 'unknown';
        _statusError = 'Door status unavailable: $e';
      });
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _send(String action) async {
    if (_sending || _reading) return;
    setState(() {
      _sending = true;
      _feedback = 'Sending $action command…';
    });
    try {
      await VestaService.instance.sendDoorCommand(action);
      if (mounted) setState(() => _feedback = 'Door command accepted.');
    } catch (e) {
      if (mounted) setState(() => _feedback = 'Door command unconfirmed: $e');
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        await _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_reading && !_sending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Classroom Door', style: Theme.of(context).textTheme.titleMedium),
            Text(_statusError ?? 'Door status: $_state'),
            Wrap(spacing: 12, children: [
              ElevatedButton(
                onPressed: enabled && _state == 'closed' ? () => _send('open') : null,
                child: const Text('Open Door'),
              ),
              ElevatedButton(
                onPressed: enabled && _state == 'open' ? () => _send('close') : null,
                child: const Text('Close Door'),
              ),
            ]),
            if (_feedback != null) Text(_feedback!),
          ],
        ),
      ),
    );
  }
}

class CurtainControlCard extends StatefulWidget {
  const CurtainControlCard({super.key});

  @override
  State<CurtainControlCard> createState() => _CurtainControlCardState();
}

class _CurtainControlCardState extends State<CurtainControlCard> {
  static const Color _blue = Color(0xFF4CC9FF);

  bool _busy = false;
  bool _refreshing = false;
  bool _hasStatus = false;
  String _state = 'unknown';
  double? _position;
  String? _feedback;
  bool _feedbackIsError = false;
  Timer? _pollTimer;


  @override
  void initState() {
    super.initState();
    unawaited(_refreshStatus());
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(_refreshStatus());
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();

    super.dispose();
  }

  Future<void> _refreshStatus() async {
    if (_refreshing || _busy) return;
    setState(() => _refreshing = true);
    try {
      final status = await VestaService.instance.fetchCurtainStatus();
      if (!mounted) return;
      setState(() {
        _state = status['state'] as String;
        _position = status['position'] as double?;
        _hasStatus = true;
        if (_feedbackIsError) {
          _feedback = null;
          _feedbackIsError = false;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hasStatus = false;
        _state = 'unknown';
        _position = null;
        _feedback = 'Curtain API unavailable: $e';
        _feedbackIsError = true;
      });
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _sendAction(String action) async {
    if (_busy || _refreshing || !_hasStatus) return;

    setState(() {
      _busy = true;
      _feedback = 'Sending $action command...';
      _feedbackIsError = false;
    });
    var accepted = false;
    try {
      await VestaService.instance.sendCurtainCommand(action);
      accepted = true;
      if (!mounted) return;
      setState(() {
        _feedback = '$action command accepted. Checking actual status...';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = 'Could not confirm curtain command: $e';
        _feedbackIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (accepted) unawaited(_refreshStatus());
      }
    }
  }

  String get _statusLabel {
    switch (_state) {
      case 'open':
      case 'opened':
        return 'Open';
      case 'closed':
      case 'close':
        return 'Closed';
      case 'opening':
        return 'Opening...';
      case 'closing':
        return 'Closing...';
      case 'stopped':
      case 'stop':
        return 'Stopped';
      default:
        return _hasStatus ? _state : 'Unavailable';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = _hasStatus && !_busy && !_refreshing;
    final position = _position;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Curtain Control',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF111D2E),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.blinds_rounded, color: _blue, size: 28),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Classroom Curtain',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        SizedBox(height: 3),
                        Text('Open, close, or stop',
                            style: TextStyle(
                                color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(
                    _hasStatus ? Icons.circle : Icons.error_outline,
                    size: 12,
                    color: _hasStatus ? Colors.greenAccent : Colors.orangeAccent,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text('Status: $_statusLabel',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Text(position == null ? '--' : '${position.round()}%',
                      style: const TextStyle(color: _blue)),
                ],
              ),
              const SizedBox(height: 12),
              if (position != null) LinearProgressIndicator(
                value: position / 100,
                backgroundColor: Colors.white12,
                minHeight: 7,
                color: _blue,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(height: 8),
              if (_refreshing || _busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(minHeight: 2),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isEnabled ? () => _sendAction('open') : null,
                      icon: const Icon(Icons.keyboard_arrow_up),
                      label: const Text('Open'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isEnabled ? () => _sendAction('close') : null,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      label: const Text('Close'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: isEnabled ? () => _sendAction('stop') : null,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Stop'),
                ),
              ),
              if (_feedback != null) ...[
                const SizedBox(height: 12),
                Text(
                  _feedback!,
                  style: TextStyle(
                    fontSize: 12,
                    color: _feedbackIsError
                        ? Colors.redAccent
                        : Colors.white70,
                  ),
                ),
              ],
              if (!_hasStatus) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _refreshing ? null : _refreshStatus,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry status'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class SensorScreen extends StatelessWidget {
  const SensorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = VestaService.instance;
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Live Sensors',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Classroom environment monitoring',
                      style: TextStyle(
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),

                Chip(
                  label: Text(service.connected ? 'API Connected' : 'Offline'),
                ),
              ],
            ),

            const SizedBox(height: 8),
            if (service.connected && service.simulationMode)
              const Text(
                'REPLAY MODE · Simulated sensor readings',
                style: TextStyle(fontSize: 11, color: Colors.amberAccent),
              ),
            const SizedBox(height: 25),

            Row(
              children: [
                Expanded(
                  child: _sensorCard(
                    Icons.thermostat,
                    'Temperature',
                    sensorDisplay(service, 'temperature', '°C'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _sensorCard(
                    Icons.water_drop,
                    'Humidity',
                    sensorDisplay(service, 'humidity', '%'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            const Text('Safety Sensors',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _SafetyReadings(key: ValueKey('${service.ip}:${service.port}/${service.apiKey.hashCode}')),
            const SizedBox(height: 24),

            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF111D2E),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFF4CC9FF)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      service.connected
                          ? 'Temperature and humidity come from /sensors. '
                            'Unavailable data appears as --. '
                            'Replay mode uses simulated sensor values.'
                          : 'Backend offline or not configured. '
                            'Set the laptop or Raspberry Pi address in Settings.',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _sensorCard(
    IconData icon,
    String title,
    String value,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF111D2E),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: const Color(0xFF4CC9FF),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

}

class _SafetyReadings extends StatefulWidget {
  const _SafetyReadings({required super.key});

  @override
  State<_SafetyReadings> createState() => _SafetyReadingsState();
}

class _SafetyReadingsState extends State<_SafetyReadings> {
  Map<String, dynamic>? _sample;
  final _elapsed = Stopwatch();
  Timer? _timer;
  bool _busy = false;
  bool _failed = false;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_sample != null) setState(() {});
      if (++_ticks % 2 == 0) unawaited(_refresh());
    });
  }

  Future<void> _refresh() async {
    if (_busy || VestaService.instance.ip.isEmpty) return;
    _busy = true;
    final requestTime = Stopwatch()..start();
    try {
      final data = await VestaService.instance.fetchSafetyStatus();
      if (!mounted) return;
      setState(() {
        _sample = data;
        _elapsed.reset();
        _elapsed.start();
        _ageAtReceipt = (data['age_seconds'] is num)
            ? (data['age_seconds'] as num).toDouble() + requestTime.elapsedMilliseconds / 1000
            : double.nan;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
    }
  }

  double _ageAtReceipt = double.nan;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _sample;
    final age = _ageAtReceipt + _elapsed.elapsedMilliseconds / 1000;
    final fresh = !_failed && data?['device_status'] == 'online' &&
        data?['stale'] == false && age.isFinite && age >= 0 && age < 5;
    String? notice;
    if (_failed) {
      notice = 'Safety API unavailable';
    } else if (data == null) {
      notice = 'Waiting for data';
    } else if (data['device_status'] == 'offline' || age >= 15) {
      notice = 'Safety device offline';
    } else if (!fresh) {
      notice = 'No fresh reading';
    } else if (data['alarm'] == true) {
      notice = 'Safety alarm active';
    }

    final sensors = data?['sensors'];
    Widget card(String key, String title, IconData icon) {
      final entry = sensors is Map ? sensors[key] : null;
      final value = entry is Map ? entry['value'] : null;
      final valid = entry is Map && entry['unit'] == 'adc_count' &&
          value is int && value >= 0 && value <= 4095;
      var status = 'Unknown';
      if (fresh && key != 'water' && data?['gas_ready'] == false) {
        status = 'Warming up';
      } else if (fresh && valid && (key == 'water' || data?['gas_ready'] == true)) {
        if (entry['status'] == 'detected') status = 'Detected';
        if (entry['status'] == 'clear') status = 'Clear';
      }
      final color = status == 'Detected' ? Colors.redAccent
          : status == 'Clear' ? Colors.greenAccent : Colors.amberAccent;
      return Card(
        color: const Color(0xFF111D2E),
        child: ListTile(
          leading: Icon(icon, color: color),
          title: Text(title),
          subtitle: Text(status, style: TextStyle(color: color)),
          trailing: Text(fresh && valid ? '$value ADC' : '—'),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (notice != null) Text(notice),
      card('water', 'Water Leak', Icons.water_drop_outlined),
      card('fumes', 'Fumes (MQ-2)', Icons.air),
      card('gas', 'Gas (MQ-4)', Icons.sensors),
    ]);
  }
}
