import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(NeonBeatsApp());
}

class NeonBeatsApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NEON BEATS',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Color(0xFF080010),
      ),
      home: MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with SingleTickerProviderStateMixin {
  int _tab = 0;
  final AudioPlayer _player = AudioPlayer();
  final OnAudioQuery _query = OnAudioQuery();
  List<SongModel> offlineSongs = [];
  List<dynamic> onlineSongs = [];
  List<dynamic> favs = [];
  String currentTitle = "NEON BEATS";
  String currentArtist = "Select a song to play";
  String currentImage = "";
  bool isPlaying = false;
  bool isOnlineMode = false;
  bool _shuffle = false;
  bool _repeat = false;
  late AnimationController _anim;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: Duration(milliseconds: 800))..repeat(reverse: true);
    _loadOffline();
    _searchOnline("Neon");
    _player.playerStateStream.listen((s) {
      if (mounted) setState(() => isPlaying = s.playing);
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _player.dispose();
    super.dispose();
  }

  // FIXED: Crash wenna ba!
  Future<void> _loadOffline() async {
    try {
      var audioStatus = await Permission.audio.request();
      var storageStatus = await Permission.storage.request();
      if (audioStatus.isDenied && storageStatus.isDenied) {
        return;
      }
      var list = await _query.querySongs();
      if (mounted) setState(() => offlineSongs = list);
    } catch (e) {
      print("Offline load error: $e");
    }
  }

  // FIXED: Internet naththam crash wenne na!
  Future<void> _searchOnline(String q) async {
    if (q.isEmpty) return;
    try {
      final res = await http.get(Uri.parse("https://itunes.apple.com/search?term=${Uri.encodeComponent(q)}&media=music&limit=30")).timeout(Duration(seconds: 10));
      if (res.statusCode == 200 && mounted) {
        setState(() => onlineSongs = json.decode(res.body)['results']);
      }
    } catch (e) {
      print("Online search error: $e");
    }
  }

  // FIXED: Play karaddi crash wenne na!
  Future<void> _playOffline(int i) async {
    try {
      isOnlineMode = false;
      setState(() {
        currentTitle = offlineSongs[i].title;
        currentArtist = offlineSongs[i].artist ?? "Unknown";
        currentImage = "";
      });
      await _player.setFilePath(offlineSongs[i].data);
      _player.play();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Cannot play this song")));
    }
  }

  Future<void> _playOnline(dynamic s) async {
    try {
      isOnlineMode = true;
      setState(() {
        currentTitle = s['trackName'] ?? "Unknown";
        currentArtist = s['artistName'] ?? "";
        currentImage = (s['artworkUrl100'] ?? "").toString().replaceAll("100x100", "600x600");
      });
      if (s['previewUrl'] != null) {
        await _player.setUrl(s['previewUrl']);
        _player.play();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Cannot play online song")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF080010), Color(0xFF2A0055), Color(0xFF0A0A2A)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _header(),
              Expanded(child: _tab == 0 ? _homeTab() : _tab == 1 ? _searchTab() : _libraryTab()),
              _playerCard(),
              _bottomNav(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan]),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.purple.withOpacity(0.6), blurRadius: 20)],
            ),
            child: Icon(Icons.music_note, color: Colors.white, size: 28),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("NEON BEATS", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2)),
              Text("NEXT LEVEL MUSIC • FANTASY NEON", style: TextStyle(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.bold)),
            ]),
          ),
          IconButton(icon: Icon(Icons.timer, color: Colors.white), onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Sleep Timer: 30 min walin off wenawa!")));
            Future.delayed(Duration(minutes: 30), () => _player.pause());
          }),
        ],
      ),
    );
  }

  Widget _homeTab() {
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16),
      children: [
        _neonBanner(),
        SizedBox(height: 16),
        Text("🔥 TRENDING ONLINE", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        SizedBox(height: 10),
        if (onlineSongs.isEmpty) Padding(padding: EdgeInsets.all(16), child: Center(child: Text("Loading online songs...", style: TextStyle(color: Colors.white54)))),
        ...onlineSongs.take(8).map((s) => _onlineTile(s)).toList(),
        SizedBox(height: 16),
        Text("📂 OFFLINE SONGS", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        SizedBox(height: 10),
        if (offlineSongs.isEmpty) Padding(padding: EdgeInsets.all(16), child: Center(child: Text("No offline songs found.\nAllow permission!", textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)))),
        ...offlineSongs.take(8).map((s) {
          int i = offlineSongs.indexOf(s);
          return _offlineTile(s, i);
        }).toList(),
      ],
    );
  }

  Widget _neonBanner() {
    return AnimatedBuilder(
      animation: _anim,
      builder: (c, ch) => Container(
        height: 150,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(colors: [Colors.purple.withOpacity(0.8), Colors.pink, Colors.cyan]),
          boxShadow: [BoxShadow(color: Colors.purple.withOpacity(0.5 + _anim.value * 0.3), blurRadius: 30)],
        ),
        child: Stack(children: [
          Positioned(right: 10, bottom: 0, child: Icon(Icons.graphic_eq, size: 120, color: Colors.white24)),
          Padding(p
