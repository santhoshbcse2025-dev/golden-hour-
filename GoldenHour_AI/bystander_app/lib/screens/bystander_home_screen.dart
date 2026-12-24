import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../config/api_config.dart';
import '../models/emergency_models.dart';
import '../services/bystander_api_service.dart';
import '../services/web_audio_player.dart';
import '../widgets/ambient_background.dart';
import '../widgets/glass_container.dart';
import 'non_bystander_panel.dart';

class BystanderHomeScreen extends StatefulWidget {
  final BystanderApiService? apiService;

  const BystanderHomeScreen({super.key, this.apiService});

  @override
  State<BystanderHomeScreen> createState() => _BystanderHomeScreenState();
}

class _BystanderHomeScreenState extends State<BystanderHomeScreen>
    with TickerProviderStateMixin {
  late final BystanderApiService _api;
  final TextEditingController _reportController = TextEditingController();
  final AudioRecorder _recorder = AudioRecorder();
  final FlutterTts _tts = FlutterTts();
  final PlatformAudioPlayer _webAudio = PlatformAudioPlayer();

  late final AnimationController _sonarController;
  late final AnimationController _entranceController;

  String _selectedLanguage = 'en';
  double? _latitude;
  double? _longitude;
  String _locationStatus = 'Locating GPS...';
  bool _gpsLocked = false;

  bool _isRecording = false;
  bool _isSubmitting = false;
  bool _isSpeaking = false;
  bool _isPreparingAudio = false;
  bool _isNonBystanderMode = false;
  String? _errorMessage;

  BystanderReportResponse? _activeReport;
  FirstAidGuidance? _activeFirstAid;
  EmergencyRecord? _trackedEmergency;
  Timer? _statusTimer;

  static const Color _navy = Color(0xFF1C1917);
  static const Color _slate = Color(0xFF57534E);
  static const Color _coral = Color(0xFFD97706);
  static const Color _teal = Color(0xFFB45309);

  static const Map<String, String> _languages = {
    'en': 'English',
    'ta': 'தமிழ்',
    'te': 'తెలుగు',
    'hi': 'हिन्दी',
  };

  static const Map<String, String> _ttsLocales = {
    'en': 'en-IN',
    'ta': 'ta-IN',
    'te': 'te-IN',
    'hi': 'hi-IN',
  };

  static const List<Map<String, dynamic>> _quickPresets = [
    {
      'label': 'Road Accident',
      'icon': Icons.car_crash_rounded,
      'color': Color(0xFFE11D48),
      'text': 'Road accident, person is conscious with heavy bleeding on left leg',
    },
    {
      'label': 'Chest Pain',
      'icon': Icons.favorite_rounded,
      'color': Color(0xFFDC2626),
      'text': 'Person collapsed with severe chest pain and difficulty breathing',
    },
    {
      'label': 'Burns',
      'icon': Icons.local_fire_department_rounded,
      'color': Color(0xFFEA580C),
      'text': 'Fire burn injury on arm and hand, patient is awake and in pain',
    },
    {
      'label': 'Choking',
      'icon': Icons.air_rounded,
      'color': Color(0xFF0D9488),
      'text': 'Person is choking and unable to breathe or speak properly',
    },
  ];

  static const List<String> _statusSteps = [
    'reported',
    'dispatched',
    'en_route',
    'on_scene',
    'transporting',
    'arrived',
  ];

  @override
  void initState() {
    super.initState();
    _api = widget.apiService ?? BystanderApiService();

    _sonarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    _tts.setCompletionHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    });
    _fetchLocation();
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _sonarController.dispose();
    _entranceController.dispose();
    _reportController.dispose();
    _recorder.dispose();
    _webAudio.stop();
    _tts.stop();
    super.dispose();
  }

  String _firstAidImageForCategory(String category) {
    switch (category) {
      case 'bleeding':
        return 'assets/images/first_aid_bleeding.jpg';
      case 'cardiac_arrest':
        return 'assets/images/first_aid_cardiac.jpg';
      case 'burns':
        return 'assets/images/first_aid_burns.jpg';
      case 'choking':
        return 'assets/images/first_aid_choking.jpg';
      case 'fracture':
        return 'assets/images/first_aid_fracture.jpg';
      default:
        return 'assets/images/hero_ambulance.jpg';
    }
  }

  Future<void> _fetchLocation() async {
    setState(() => _locationStatus = 'Locating GPS...');
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _setFallbackLocation('Default GPS');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _setFallbackLocation('Default GPS');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _gpsLocked = true;
        _locationStatus =
            '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      });
    } catch (_) {
      _setFallbackLocation('Default GPS');
    }
  }

  void _setFallbackLocation(String label) {
    if (!mounted) return;
    setState(() {
      _latitude ??= 13.0827;
      _longitude ??= 80.2707;
      _gpsLocked = false;
      _locationStatus =
          '$label (${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)})';
    });
  }

  Future<void> _toggleVoiceRecording() async {
    if (_isSubmitting) return;

    if (_isRecording) {
      final path = await _recorder.stop();
      setState(() => _isRecording = false);
      if (path != null && path.isNotEmpty) {
        await _submitVoiceReport(path);
      }
      return;
    }

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        setState(() =>
            _errorMessage = 'Microphone permission is required for voice reporting.');
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/goldenhour_report_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(), path: filePath);
      setState(() {
        _isRecording = true;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() => _errorMessage = 'Unable to start recording: $e');
    }
  }

  Future<void> _submitTextReport() async {
    final text = _reportController.text.trim();
    if (text.isEmpty) {
      setState(() =>
          _errorMessage = 'Please describe the emergency or tap a quick scenario above.');
      return;
    }
    await _runSubmission(() async {
      return _api.reportText(
        text: text,
        language: _selectedLanguage,
        latitude: _latitude ?? 13.0827,
        longitude: _longitude ?? 80.2707,
      );
    });
  }

  Future<void> _submitVoiceReport(String filePath) async {
    await _runSubmission(() async {
      return _api.reportVoice(
        filePath: filePath,
        language: _selectedLanguage,
        latitude: _latitude ?? 13.0827,
        longitude: _longitude ?? 80.2707,
      );
    });
  }

  Future<void> _runSubmission(Future<BystanderReportResponse> Function() action) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final result = await action();
      if (!mounted) return;
      setState(() {
        _activeReport = result;
        _activeFirstAid = result.firstAid;
        _trackedEmergency = result.emergency;
      });
      _startStatusPolling(result.emergency.emergencyId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _startStatusPolling(int emergencyId) {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _refreshEmergencyStatus(emergencyId);
    });
  }

  Future<void> _refreshEmergencyStatus(int emergencyId) async {
    try {
      final latest = await _api.getEmergencyStatus(emergencyId);
      if (mounted) {
        setState(() => _trackedEmergency = latest);
      }
    } catch (_) {}
  }

  Future<void> _openServerSettings() async {
    final controller = TextEditingController(text: ApiConfig.baseUrl);
    final updated = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backend Server URL'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Use http://127.0.0.1:8010 for USB (adb reverse) or your laptop Wi-Fi IP.',
              style: TextStyle(fontSize: 12.5, color: _slate),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Server URL',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('USB (127.0.0.1)'),
                  onPressed: () => controller.text = 'http://127.0.0.1:8010',
                ),
                ActionChip(
                  label: const Text('Wi-Fi (172.16.3.127)'),
                  onPressed: () => controller.text = 'http://172.16.3.127:8010',
                ),
                ActionChip(
                  label: const Text('Emulator (10.0.2.2)'),
                  onPressed: () => controller.text = 'http://10.0.2.2:8010',
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated != null && updated.trim().isNotEmpty) {
      ApiConfig.setBaseUrl(updated);
    }
  }

  Future<void> _onLanguageChanged(String language) async {
    if (_selectedLanguage == language) return;
    if (_isSpeaking) {
      _webAudio.stop();
      await _tts.stop();
      setState(() => _isSpeaking = false);
    }
    setState(() => _selectedLanguage = language);

    final emergency = _trackedEmergency;
    if (emergency != null) {
      try {
        final localized = await _api.getFirstAid(
          emergencyType: emergency.emergencyType,
          condition: emergency.patientCondition,
          language: language,
        );
        if (mounted) {
          setState(() => _activeFirstAid = localized);
        }
      } catch (_) {}
    }
  }

  Future<void> _speakFirstAid(FirstAidGuidance guidance) async {
    if (_isSpeaking) {
      _webAudio.stop();
      await _tts.stop();
      setState(() => _isSpeaking = false);
      return;
    }

    final spokenText = [
      guidance.title,
      ...guidance.steps,
      if (guidance.warnings.isNotEmpty) ...guidance.warnings,
    ].join('. ');

    setState(() => _isPreparingAudio = true);
    try {
      final wavBytes = await _api.synthesizeSpeech(
        text: spokenText,
        language: guidance.language,
      );
      if (!mounted) return;
      final played = await _webAudio.playWavBytes(
        wavBytes,
        onComplete: () {
          if (mounted) {
            setState(() => _isSpeaking = false);
          }
        },
      );
      if (played) {
        setState(() {
          _isPreparingAudio = false;
          _isSpeaking = true;
        });
        return;
      }
    } catch (_) {
      // Fall back to device/browser TTS if backend TTS is unreachable.
    } finally {
      if (mounted) {
        setState(() => _isPreparingAudio = false);
      }
    }

    final langCode = guidance.language.toLowerCase();
    final targetLocale = _ttsLocales[langCode] ?? 'en-IN';
    try {
      final rawVoices = await _tts.getVoices;
      if (rawVoices is List) {
        for (final item in rawVoices) {
          if (item is Map) {
            final locale = (item['locale'] ?? '').toString().toLowerCase();
            final name = (item['name'] ?? '').toString();
            if (locale == targetLocale.toLowerCase() ||
                locale.startsWith('$langCode-') ||
                locale.startsWith('${langCode}_') ||
                locale == langCode) {
              if (name.isNotEmpty) {
                await _tts.setVoice({
                  'name': name,
                  'locale': (item['locale'] ?? targetLocale).toString(),
                });
              }
              break;
            }
          }
        }
      }
    } catch (_) {}

    await _tts.setLanguage(targetLocale);
    await _tts.setSpeechRate(0.45);
    setState(() => _isSpeaking = true);
    await _tts.speak(spokenText);
  }

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return const Color(0xFFE11D48);
      case 'high':
        return const Color(0xFFEA580C);
      case 'medium':
        return const Color(0xFFD97706);
      default:
        return _teal;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFDF7),
      body: AmbientBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildGlassTopBar(),
              Expanded(
                child: FadeTransition(
                  opacity: CurvedAnimation(
                    parent: _entranceController,
                    curve: Curves.easeOut,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 920;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1220),
                            child: isWide
                                ? Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 5, child: _buildLeftColumn()),
                                      const SizedBox(width: 24),
                                      Expanded(flex: 6, child: _buildRightColumn()),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _buildLeftColumn(),
                                      const SizedBox(height: 24),
                                      _buildRightColumn(),
                                    ],
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1220),
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            borderRadius: 20,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/golden_hour_logo.png',
                        height: 42,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.4,
                            ),
                            children: [
                              TextSpan(
                                text: 'GoldenHour ',
                                style: TextStyle(color: _navy),
                              ),
                              TextSpan(
                                text: 'AI',
                                style: TextStyle(color: _coral),
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'Bystander Emergency Portal',
                          style: TextStyle(
                            color: _slate,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: _gpsLocked
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _gpsLocked
                              ? _teal.withValues(alpha: 0.35)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _gpsLocked ? _teal : const Color(0xFFD97706),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            _locationStatus,
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: _fetchLocation,
                            child: const Icon(
                              Icons.refresh_rounded,
                              size: 15,
                              color: _slate,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Backend Server URL',
                      onPressed: _openServerSettings,
                      icon: const Icon(Icons.dns_rounded, color: _slate),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: _languages.entries.map((entry) {
                          final selected = entry.key == _selectedLanguage;
                          return GestureDetector(
                            onTap: () => _onLanguageChanged(entry.key),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? _navy : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                entry.value,
                                style: TextStyle(
                                  color: selected ? Colors.white : _slate,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeftColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassContainer(
          padding: const EdgeInsets.all(6),
          borderRadius: 16,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _isNonBystanderMode = false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: !_isNonBystanderMode ? _coral : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Bystander Mode',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: !_isNonBystanderMode ? Colors.white : _slate,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _isNonBystanderMode = true),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: _isNonBystanderMode ? _navy : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Non-Bystander (Solo / Drive)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isNonBystanderMode ? const Color(0xFFFDE68A) : _slate,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_isNonBystanderMode)
          NonBystanderPanel(
            api: _api,
            latitude: _latitude ?? 13.0827,
            longitude: _longitude ?? 80.2707,
            onAutoSosDispatched: (emergency) {
              setState(() => _trackedEmergency = emergency);
              _startStatusPolling(emergency.emergencyId);
            },
          )
        else
          _buildBystanderReportCard(),
      ],
    );
  }

  Widget _buildBystanderReportCard() {
    return GlassContainer(
      padding: const EdgeInsets.all(24),
      borderRadius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Report Emergency',
            style: TextStyle(
              color: _navy,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Speak in Tamil, Telugu, Hindi, or English — or describe the emergency below.',
            style: TextStyle(color: _slate, fontSize: 13.5),
          ),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 176,
              height: 176,
              child: AnimatedBuilder(
                animation: _sonarController,
                builder: (context, _) {
                  final intensity = _isRecording ? 0.65 : 0.30;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      _sosWave(_sonarController.value, intensity),
                      _sosWave((_sonarController.value + 0.33) % 1.0, intensity),
                      _sosWave((_sonarController.value + 0.66) % 1.0, intensity),
                      GestureDetector(
                        onTap: _isSubmitting ? null : _toggleVoiceRecording,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          width: _isRecording ? 114 : 106,
                          height: _isRecording ? 114 : 106,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: _isRecording
                                  ? const [Color(0xFFEA580C), _coral]
                                  : const [_coral, Color(0xFFB45309)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _coral.withValues(alpha: _isRecording ? 0.45 : 0.3),
                                blurRadius: _isRecording ? 28 : 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                                color: Colors.white,
                                size: 38,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isRecording ? 'STOP' : 'SOS VOICE',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              _isRecording
                  ? 'Listening... Tap again to send'
                  : 'Record Voice Report',
              style: TextStyle(
                color: _isRecording ? _coral : _slate,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'QUICK SCENARIOS',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickPresets.map((preset) {
              final color = preset['color'] as Color;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _reportController.text = preset['text'] as String,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                    boxShadow: [
                      BoxShadow(
                        color: _navy.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(preset['icon'] as IconData, size: 16, color: color),
                      const SizedBox(width: 7),
                      Text(
                        preset['label'] as String,
                        style: const TextStyle(
                          color: _navy,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _reportController,
            maxLines: 3,
            style: const TextStyle(color: _navy),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              labelText: 'Describe patient condition & injuries',
              labelStyle: const TextStyle(color: _slate),
              hintText: 'e.g., Road accident, patient conscious with leg bleeding',
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _teal, width: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                colors: [_coral, Color(0xFFB45309)],
              ),
              boxShadow: [
                BoxShadow(
                  color: _coral.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submitTextReport,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isSubmitting ? 'Analyzing with AI...' : 'Send Text Emergency Report',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE4E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _coral.withValues(alpha: 0.45)),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(
                  color: Color(0xFF9F1239),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sosWave(double progress, double intensity) {
    final size = 106 + (progress * 70);
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * intensity;
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: _coral.withValues(alpha: opacity),
            width: 2,
          ),
        ),
      ),
    );
  }

  Widget _buildRightColumn() {
    final emergency = _trackedEmergency;
    final firstAid = _activeFirstAid ?? _activeReport?.firstAid;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      child: (emergency == null && firstAid == null)
          ? _buildEmptyResponseState()
          : Column(
              key: ValueKey('active_${emergency?.emergencyId}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (emergency != null) _buildStatusCard(emergency),
                if (firstAid != null) ...[
                  const SizedBox(height: 18),
                  _buildFirstAidCard(firstAid),
                ],
              ],
            ),
    );
  }

  Widget _buildEmptyResponseState() {
    return GlassContainer(
      key: const ValueKey('empty_state'),
      padding: const EdgeInsets.all(24),
      borderRadius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              'assets/images/hero_ambulance.jpg',
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Visual AI Triage & First-Aid Guide',
            style: TextStyle(
              color: _navy,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Submit a report on the left to receive illustrated first-aid steps and live ambulance dispatch updates.',
            style: TextStyle(color: _slate, fontSize: 13.5, height: 1.4),
          ),
          const SizedBox(height: 18),
          _buildPipelineStep(
            '1',
            'Multilingual AI Extraction',
            'Converts Tamil, Telugu, Hindi, or English voice/text into structured triage data.',
          ),
          const SizedBox(height: 10),
          _buildPipelineStep(
            '2',
            'Illustrated First-Aid Guidance',
            'Displays verified visual steps and regional-language voice instructions.',
          ),
          const SizedBox(height: 10),
          _buildPipelineStep(
            '3',
            'Live Dispatch Tracking',
            'Follows ambulance assignment and hospital arrival in real time.',
          ),
        ],
      ),
    );
  }

  Widget _buildPipelineStep(String num, String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: const Color(0xFFFEF3C7),
            child: Text(
              num,
              style: const TextStyle(
                color: _teal,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: _slate,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(EmergencyRecord emergency) {
    final sevColor = _severityColor(emergency.severity);
    final currentIndex = _statusSteps.indexOf(emergency.status.toLowerCase());

    return GlassContainer(
      padding: const EdgeInsets.all(22),
      borderRadius: 26,
      borderColor: sevColor.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Emergency #${emergency.emergencyId}',
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: sevColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: sevColor.withValues(alpha: 0.45)),
                ),
                child: Text(
                  emergency.severity.toUpperCase(),
                  style: TextStyle(
                    color: sevColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: _slate),
                onPressed: () => _refreshEmergencyStatus(emergency.emergencyId),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _statusSteps.asMap().entries.map((entry) {
              final active = currentIndex >= 0 && entry.key <= currentIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFFEF3C7) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: active ? _teal : const Color(0xFFFDE68A),
                  ),
                ),
                child: Text(
                  entry.value.replaceAll('_', ' ').toUpperCase(),
                  style: TextStyle(
                    color: active ? const Color(0xFF92400E) : const Color(0xFF94A3B8),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          _infoRow('Type', emergency.emergencyType.replaceAll('_', ' ')),
          _infoRow('Condition', emergency.patientCondition),
          if (emergency.injuryDetails != null)
            _infoRow('Injuries', emergency.injuryDetails!),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontSize: 13.5),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                color: _slate,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(color: _navy),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFirstAidCard(FirstAidGuidance guidance) {
    final imagePath = _firstAidImageForCategory(guidance.category);

    return GlassContainer(
      padding: const EdgeInsets.all(22),
      borderRadius: 26,
      borderColor: _teal.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              imagePath,
              height: 190,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.medical_services_rounded, color: _teal),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  guidance.title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: _isPreparingAudio ? null : () => _speakFirstAid(guidance),
                style: FilledButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                ),
                icon: _isPreparingAudio
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                      ),
                label: Text(
                  _isPreparingAudio
                      ? 'Loading Voice...'
                      : (_isSpeaking ? 'Stop' : 'Read Aloud'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...guidance.steps.asMap().entries.map(
                (entry) => Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: const Color(0xFFFEF3C7),
                        child: Text(
                          '${entry.key + 1}',
                          style: const TextStyle(
                            color: _teal,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: const TextStyle(
                            color: _navy,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          if (guidance.warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE4E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _coral.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'IMPORTANT WARNINGS',
                    style: TextStyle(
                      color: Color(0xFFB45309),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...guidance.warnings.map(
                    (w) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• $w',
                        style: const TextStyle(
                          color: Color(0xFF881337),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
