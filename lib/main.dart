import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(NeonBeatsApp());
}

class NeonBeatsApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NEON BEATS',
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Color(0xFF080010)),
      home: PermissionScreen(),
    );
  }
}

// ============ 1. PERMISSION SCREEN - NORMAL PLAYER WAGE ============
class PermissionScreen extends StatefulWidget {
  @override
  _PermissionScreenState createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  bool _loading = false;

  Future<void> _askPermission() async {
    setState(() => _loading = true);

    // Android 13+ walata AUDIO permission, kalin walata STORAGE
    var audioStatus = await Permission.audio.request();
    var storageStatus = await Permission.storage.request();
    var mediaStatus = await Permission.mediaLibrary.request();

    setState(() => _loading = false);

    // Ekak hari allow unoth app eka open karanawa
    if (audioStatus.isGranted || storageStatus.isGranted || mediaStatus.isGranted || audioStatus.isLimited) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MainScreen()));
    } else if (audioStatus.isPermanentlyDenied || storageStatus.isPermanentlyDenied) {
      // User Block karala nam Settings open karanawa
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Settings wala gihin Music Permission ON karanna!")));
      await openAppSettings();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Permission nathuwa offline songs penne na, Online songs play karanna puluwan!")));
      // Permission denne naththamuth Online walata yanna puluwan
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MainScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF080010),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan]),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.music_note, size: 80, color: Colors.white),
              ),
              SizedBox(height: 32),
              Text("NEON BEATS", textAlign: TextAlign.center, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 2)),
              SizedBox(height: 8),
              Text("NEXT LEVEL MUSIC", style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
              SizedBox(height: 32),
              Text("Oyage Phone eke thiyena songs play karanna\nMusic Permission one!", textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5)),
              SizedBox(height: 32),
              _loading
                  ? CircularProgressIndicator(color: Colors.pinkAccent)
                  : GestureDetector(
                      onTap: _askPermission,
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan]), borderRadius: BorderRadius.circular(20)),
                        child: Text("🎵 ALLOW MUSIC ACCESS", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
              SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => MainScreen()));
                },
                child: Text("Skip - Online Songs Only", style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============ 2. MAIN SCREEN ============
class MainScreen extends StatefulWidget {
  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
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

  @override
  void initState() {
    super.initState();
    _loadOfflineSafe();
    _searchOnline("Neon");
    _player.playerStateStream.listen((s) {
      if (mounted) setState(() => isPlaying = s.playing);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadOfflineSafe() async {
    try {
      // Permission thiyenawada balala witharai load karanne
      if (await Permission.audio.isGranted || await Permission.storage.isGranted) {
        var list = await _query.querySongs();
        if (mounted) setState(() => offlineSongs = list);
      }
    } catch (e) {
      print("Offline error $e");
    }
  }

  Future<void> _searchOnline(String q) async {
    if (q.isEmpty) return;
    try {
      final res = await http.get(Uri.parse("https://itunes.apple.com/search?term=${Uri.encodeComponent(q)}&media=music&limit=30"));
      if (res.statusCode == 200 && mounted) {
        setState(() => onlineSongs = json.decode(res.body)['results']);
      }
    } catch (e) {
      print("Online error $e");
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Cannot play this song")));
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
      print("Play error $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF080010),
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(child: _tab == 0 ? _homeTab() : _tab == 1 ? _searchTab() : _libraryTab()),
            _playerCard(),
            _bottomNav(),
          ],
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("NEON BEATS", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                Text("NEXT LEVEL MUSIC", style: TextStyle(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeTab() {
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16),
      children: [
        Container(
          height: 140,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan])),
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("FANTASY", style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                Text("NEON VIBES", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                SizedBox(height: 8),
                Text("Spotify walata wada NEXT LEVEL!", style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
        SizedBox(height: 16),
        Text("TRENDING ONLINE", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        SizedBox(height: 10),
        Column(children: onlineSongs.take(8).map((s) => _onlineTile(s)).toList()),
        SizedBox(height: 16),
        Text("OFFLINE SONGS (${offlineSongs.length})", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        SizedBox(height: 10),
        if (offlineSongs.isEmpty)
          Padding(padding: EdgeInsets.all(16), child: Text("Offline songs naththam Permission denna!", style: TextStyle(color: Colors.white54))),
        Column(
          children: offlineSongs.take(8).map((s) {
            int i = offlineSongs.indexOf(s);
            return _offlineTile(s, i);
          }).toList(),
        ),
      ],
    );
  }

  Widget _searchTab() {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.all(16),
          child: TextField(
            style: TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: "Search songs...",
              hintStyle: TextStyle(color: Colors.white54),
              prefixIcon: Icon(Icons.search, color: Colors.pinkAccent),
              filled: true,
              fillColor: Colors.white.withOpacity(0.1),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
            ),
            onSubmitted: _searchOnline,
          ),
        ),
        Expanded(child: ListView(children: onlineSongs.map((s) => _onlineTile(s)).toList())),
      ],
    );
  }

  Widget _libraryTab() {
    return ListView(
      children: [
        Padding(padding: EdgeInsets.all(16), child: Text("FAVOURITES (${favs.length})", style: TextStyle(fontWeight: FontWeight.bold))),
        Column(children: favs.map((s) => _onlineTile(s)).toList()),
        Padding(padding: EdgeInsets.all(16), child: Text("OFFLINE (${offlineSongs.length})", style: TextStyle(fontWeight: FontWeight.bold))),
        Column(children: offlineSongs.asMap().entries.map((e) => _offlineTile(e.value, e.key)).toList()),
      ],
    );
  }

  Widget _onlineTile(dynamic s) {
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(s['artworkUrl100'] ?? "", width: 50, height: 50, fit: BoxFit.cover, errorBuilder: (c, e, st) => Container(width: 50, height: 50, color: Colors.purple, child: Icon(Icons.music_note, color: Colors.white))),
        ),
        title: Text(s['trackName'] ?? "", maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text(s['artistName'] ?? "", style: TextStyle(color: Colors.white54)),
        trailing: Icon(Icons.play_circle_fill, color: Colors.cyanAccent, size: 32),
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
      decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF2A0055), Color(0xFF1A0033)]), borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: currentImage.isNotEmpty ? Image.network(currentImage, width: 55, height: 55, fit: BoxFit.cover, errorBuilder: (c, e, st) => Container(width: 55, height: 55, color: Colors.purple, child: Icon(Icons.music_note, color: Colors.white))) : Container(width: 55, height: 55, color: Colors.purple, child: Icon(Icons.music_note, color: Colors.white)),
              ),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(currentTitle, maxLines: 1, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), Text(currentArtist, maxLines: 1, style: TextStyle(color: Colors.white70, fontSize: 12))])),
            ],
          ),
          SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(icon: Icon(Icons.skip_previous, size: 32), onPressed: () {}),
              GestureDetector(
                onTap: () async {
                  if (isPlaying) {
                    await _player.pause();
                  } else {
                    await _player.play();
                  }
                },
                child: Container(padding: EdgeInsets.all(12), decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Colors.purple, Colors.pink, Colors.cyan])), child: Icon(isPlaying ? Icons.pause : Icons.play_arrow, size: 32, color: Colors.white)),
              ),
              IconButton(icon: Icon(Icons.skip_next, size: 32), onPressed: () {}),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomNav() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [_navBtn(Icons.home, "Home", 0), _navBtn(Icons.search, "Search", 1), _navBtn(Icons.library_music, "Library", 2)],
      ),
    );
  }

  Widget _navBtn(IconData icon, String label, int idx) {
    bool sel = _tab == idx;
    return TextButton(
      onPressed: () => setState(() => _tab = idx),
      child: Column(children: [Icon(icon, color: sel ? Colors.cyanAccent : Colors.white54), Text(label, style: TextStyle(color: sel ? Colors.cyanAccent : Colors.white54, fontSize: 11))]),
    );
  }
}
