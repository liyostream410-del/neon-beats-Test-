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
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Color(0xFF080010)),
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

  Future<void> _loadOffline() async {
    try {
      await Permission.audio.request();
      await Permission.storage.request();
      var list = await _query.querySongs();
      if (mounted) setState(() => offlineSongs = list);
    } catch (e) {
      print("Offline error: $e");
    }
  }

  Future<void> _searchOnline(String q) async {
    if (q.isEmpty) return;
    try {
      final res = await http.get(Uri.parse("https://itunes.apple.com/search?term=${Uri.encodeComponent(q)}&media=music&limit=30")).timeout(Duration(seconds: 10));
      if (res.statusCode == 200 && mounted) {
        setState(() => onlineSongs = json.decode(res.body)['results']);
      }
    } catch (e) {
      print("Online error: $e");
    }
  }

  Future<void> _playOffline(int i) async {
    try {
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
          gradient: LinearGradient(colors: [Color(0xFF080010), Color(0xFF2A0055), Color(0xFF0A0A2A)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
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
            decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan]), borderRadius: BorderRadius.circular(16)),
            child: Icon(Icons.music_note, color: Colors.white, size: 28),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("NEON BEATS", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2)),
              Text("NEXT LEVEL MUSIC", style: TextStyle(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.bold)),
            ]),
          ),
          IconButton(icon: Icon(Icons.timer, color: Colors.white), onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Sleep Timer ON!")));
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
        if (onlineSongs.isEmpty) Center(child: Padding(padding: EdgeInsets.all(16), child: Text("Loading...", style: TextStyle(color: Colors.white54)))),
        ...onlineSongs.take(8).map((s) => _onlineTile(s)).toList(),
        SizedBox(height: 16),
        Text("📂 OFFLINE SONGS", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        SizedBox(height: 10),
        if (offlineSongs.isEmpty) Center(child: Padding(padding: EdgeInsets.all(16), child: Text("No offline songs", style: TextStyle(color: Colors.white54)))),
        ...offlineSongs.take(8).map((s) {
          int i = offlineSongs.indexOf(s);
          return _offlineTile(s, i);
        }).toList(),
      ],
    );
  }

  Widget _neonBanner() {
    return Container(
      height: 150,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan])),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("FANTASY", style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
          Text("NEON VIBES", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
          SizedBox(height: 8),
          Text("Spotify walata wada NEXT LEVEL!", style: TextStyle(color: Colors.white70)),
        ]),
      ),
    );
  }

  Widget _searchTab() {
    return Column(children: [
      Padding(
        padding: EdgeInsets.all(16),
        child: TextField(
          style: TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: "Search songs...", hintStyle: TextStyle(color: Colors.white54), prefixIcon: Icon(Icons.search, color: Colors.pinkAccent), filled: true, fillColor: Colors.white.withOpacity(0.1), border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)),
          onSubmitted: _searchOnline,
        ),
      ),
      Expanded(child: onlineSongs.isEmpty ? Center(child: CircularProgressIndicator(color: Colors.pinkAccent)) : ListView(children: onlineSongs.map((s) => _onlineTile(s)).toList())),
    ]);
  }

  Widget _libraryTab() {
    return ListView(children: [
      Padding(padding: EdgeInsets.all(16), child: Text("❤️ FAVOURITES (${favs.length})", style: TextStyle(fontWeight: FontWeight.bold))),
      ...favs.map((s) => _onlineTile(s)).toList(),
      Padding(padding: EdgeInsets.all(16), child: Text("📂 OFFLINE (${offlineSongs.length})", style: TextStyle(fontWeight: FontWeight.bold))),
      ...offlineSongs.asMap().entries.map((e) => _offlineTile(e.value, e.key)).toList(),
    ]);
  }

  Widget _onlineTile(dynamic s) {
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(s['artworkUrl100'] ?? "", width: 50, height: 50, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 50, height: 50, color: Colors.purple, child: Icon(Icons.music_note, color: Colors.white)))),
        title: Text(s['trackName'] ?? "", maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text(s['artistName'] ?? "", style: TextStyle(color: Colors.white54)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: Icon(Icons.favorite_border, color: Colors.pink), onPressed: () => setState(() => favs.add(s))),
          Icon(Icons.play_circle_fill, color: Colors.cyanAccent, size: 32),
        ]),
        onTap: () => _playOnline(s),
      ),
    );
  }

  Widget _offlineTile(SongModel s, int i) {
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Container(width: 50, height: 50, decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.purple, Colors.pink]), borderRadius: BorderRadius.circular(10)), child: Icon(Icons.music_note, color: Colors.white)),
        title: Text(s.title, maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text(s.artist ?? "Unknown", style: TextStyle(color: Colors.white54)),
        trailing: Icon(Icons.play_circle_fill, color: Colors.purpleAccent, size: 32),
        onTap: () => _playOffline(i),
      ),
    );
  }

  Widget _playerCard() {
    return Container(
      margin: EdgeInsets.all(12),
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF2A0055), Color(0xFF1A0033)]), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.purpleAccent.withOpacity(0.5))),
      child: Column(children: [
        Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: currentImage.isNotEmpty ? Image.network(currentImage, width: 55, height: 55, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 55, height: 55, color: Colors.purple, child: Icon(Icons.music_note, color: Colors.white))) : Container(width: 55, height: 55, color: Colors.purple, child: Icon(Icons.music_note, color: Colors.white))),
          SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(currentTitle, maxLines: 1, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            Text(currentArtist, maxLines: 1, style: TextStyle(color: Colors.white70, fontSize: 12)),
            SizedBox(height: 6),
            Row(children: List.generate(12, (idx) => AnimatedBuilder(animation: _anim, builder: (_, __) => Container(margin: EdgeInsets.only(right: 3), width: 4, height: isPlaying ? 6 + _random.nextInt(18).toDouble() * _anim.value : 6, decoration: BoxDecoration(color: idx % 2 == 0 ? Colors.cyanAccent : Colors.pinkAccent, borderRadius: BorderRadius.circular(2))))))),
          ])),
          IconButton(icon: Icon(_shuffle ? Icons.shuffle_on : Icons.shuffle, color: _shuffle ? Colors.cyanAccent : Colors.white54), onPressed: () => setState(() => _shuffle = !_shuffle)),
          IconButton(icon: Icon(_repeat ? Icons.repeat_one_on : Icons.repeat, color: _repeat ? Colors.cyanAccent : Colors.white54), onPressed: () => setState(() => _repeat = !_repeat)),
        ]),
        SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          IconButton(icon: Icon(Icons.skip_previous, size: 32), onPressed: () {}),
          GestureDetector(
            onTap: () async {
              try {
                if (isPlaying) { await _player.pause(); } else { await _player.play(); }
              } catch (e) {}
            },
            child: Container(padding: EdgeInsets.all(12), decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan])), child: Icon(isPlaying ? Icons.pause : Icons.play_arrow, size: 32, color: Colors.white)),
          ),
          IconButton(icon: Icon(Icons.skip_next, size: 32), onPressed: () {}),
          Icon(Icons.equalizer, color: Colors.white),
        ]),
      ]),
    );
  }

  Widget _bottomNav() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _navBtn(Icons.home, "Home", 0),
        _navBtn(Icons.search, "Search", 1),
        _navBtn(Icons.library_music, "Library", 2),
      ]),
    );
  }

  Widget _navBtn(IconData icon, String label, int idx) {
    bool sel = _tab == idx;
    return TextButton(
      onPressed: () => setState(() => _tab = idx),
      child: Column(children: [
        Icon(icon, color: sel ? Colors.cyanAccent : Colors.white54),
        Text(label, style: TextStyle(color: sel ? Colors.cyanAccent : Colors.white54, fontSize: 11)),
      ]),
    );
  }
}
