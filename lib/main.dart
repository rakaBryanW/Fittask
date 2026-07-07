import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'dart:math';
import 'quest_walk.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const FitTaskApp());
}

class FitTaskApp extends StatelessWidget {
  const FitTaskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FitTask',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        primaryColor: const Color(0xFF10B981),
      ),
      home: const SplashScreen(),
    );
  }
}

// ==================== 1. SPLASH SCREEN ====================
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Ambil displayName dari Firestore agar selalu sinkron
        String displayName = user.displayName ?? 'Hunter';
        try {
          final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
          if (doc.exists) {
            displayName = doc.data()?['displayName'] ?? displayName;
          }
        } catch (e) {
          // ignore
        }
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(
              uid: user.uid,
              displayName: displayName,
            ),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(colors: [Color(0xFF064E3B), Colors.black], radius: 1.0),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bolt, size: 120, color: Color(0xFF10B981)),
            const SizedBox(height: 30),
            const Text("FITTASK", style: TextStyle(fontSize: 50, fontWeight: FontWeight.bold, letterSpacing: 10, color: Colors.white)),
            const SizedBox(height: 15),
            const Text("Level Up Your Life,\nBecome a National Legend", textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Color(0xFF10B981), letterSpacing: 2, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }
}

// ==================== 2. LOGIN / SIGN UP SCREEN ====================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool isLoginMode = true;
  bool isPasswordVisible = false;
  bool isLoading = false;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
    clientId: 'Clinet ID',
  );

  // --- Fungsi Sign Up dengan Email Verifikasi ---
  Future<void> _signUpWithEmail() async {
    setState(() => isLoading = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();
      final name = _nameController.text.trim();

      if (email.isEmpty || password.isEmpty || name.isEmpty) {
        _showErrorDialog('Data Tidak Lengkap', 'Harap isi semua field!');
        setState(() => isLoading = false);
        return;
      }

      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user!;

      await user.updateDisplayName(name);

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'displayName': name,
        'email': email,
        'rank': 'E - Awakening',
        'level': 1,
        'currentExp': 0,
        'expToNextLevel': 100,
        'totalExp': 0,
        'streak': 0,
        'restModeActive': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await user.sendEmailVerification();

      _showInfoDialog(
        'Verifikasi Email',
        'Pendaftaran berhasil! ✨\n\n'
        'Tautan verifikasi telah dikirim ke:\n'
        '$email\n\n'
        'Silakan cek kotak masuk email Anda (termasuk folder Spam)\n'
        'untuk mengaktifkan akun FitTask Anda.\n\n'
        'Setelah verifikasi, silakan login kembali.',
      );

      _emailController.clear();
      _passwordController.clear();
      _nameController.clear();

    } on FirebaseAuthException catch (e) {
      String message = 'Terjadi kesalahan.';
      if (e.code == 'email-already-in-use') {
        message = 'Email ini sudah digunakan. Silakan gunakan email lain atau login.';
      } else if (e.code == 'weak-password') {
        message = 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      } else {
        message = e.message ?? 'Gagal mendaftar.';
      }
      _showErrorDialog('Sign Up Gagal', message);
    } catch (e) {
      _showErrorDialog('Error', e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // --- Fungsi Login Email ---
  Future<void> _signInWithEmail() async {
    setState(() => isLoading = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      if (email.isEmpty || password.isEmpty) {
        _showErrorDialog('Data Tidak Lengkap', 'Harap isi email dan password!');
        setState(() => isLoading = false);
        return;
      }

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user!;

      if (!user.emailVerified) {
        await user.sendEmailVerification();
        await _auth.signOut();
        _showInfoDialog(
          'Email Belum Diverifikasi',
          'Email Anda belum diverifikasi.\n\n'
          'Kami telah mengirim ulang tautan verifikasi ke:\n'
          '$email\n\n'
          'Silakan cek kotak masuk Anda (termasuk folder Spam).',
        );
        setState(() => isLoading = false);
        return;
      }

      String displayName = user.displayName ?? 'Hunter';
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (doc.exists) {
          displayName = doc.data()?['displayName'] ?? displayName;
        }
      } catch (e) {
        // ignore
      }
      
      _navigateToHome(user.uid, displayName);
    } on FirebaseAuthException catch (e) {
      String message = 'Terjadi kesalahan.';
      if (e.code == 'user-not-found') {
        message = 'Akun dengan email ini tidak ditemukan.';
      } else if (e.code == 'wrong-password') {
        message = 'Password salah. Silakan coba lagi.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      } else if (e.code == 'user-disabled') {
        message = 'Akun ini telah dinonaktifkan.';
      } else {
        message = e.message ?? 'Gagal login.';
      }
      _showErrorDialog('Login Gagal', message);
    } catch (e) {
      _showErrorDialog('Error', e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // --- Fungsi Reset Password (Lupa Password) ---
  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    
    if (email.isEmpty) {
      _showErrorDialog('Email Kosong', 'Masukkan alamat email Anda terlebih dahulu.');
      return;
    }

    setState(() => isLoading = true);
    try {
      await _auth.sendPasswordResetEmail(email: email);
      _showInfoDialog(
        'Reset Password',
        'Tautan reset password telah dikirim ke:\n'
        '$email\n\n'
        'Silakan cek kotak masuk email Anda (termasuk folder Spam)\n'
        'untuk membuat password baru.',
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Terjadi kesalahan.';
      if (e.code == 'user-not-found') {
        message = 'Tidak ada akun dengan email ini.';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid.';
      } else {
        message = e.message ?? 'Gagal mengirim email reset password.';
      }
      _showErrorDialog('Reset Password Gagal', message);
    } catch (e) {
      _showErrorDialog('Error', e.toString());
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // --- Fungsi Google Sign-In ---
  Future<void> _signInWithGoogle() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        if (mounted) setState(() => isLoading = false);
        return;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCred = await _auth.signInWithCredential(credential);
      final User user = userCred.user!;

      final docRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final doc = await docRef.get();
      if (!doc.exists) {
        final displayName = user.displayName ?? 'Hunter';
        await docRef.set({
          'displayName': displayName,
          'email': user.email ?? '',
          'rank': 'E - Awakening',
          'level': 1,
          'currentExp': 0,
          'expToNextLevel': 100,
          'totalExp': 0,
          'streak': 0,
          'restModeActive': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      String displayName = user.displayName ?? 'Hunter';
      if (doc.exists) {
        displayName = doc.data()?['displayName'] ?? displayName;
      }

      if (mounted) {
        _navigateToHome(user.uid, displayName);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        String message = 'Terjadi kesalahan autentikasi.';
        if (e.code == 'account-exists-with-different-credential') {
          message = 'Akun dengan email ini sudah terdaftar dengan metode lain.';
        } else if (e.code == 'invalid-credential') {
          message = 'Kredensial tidak valid. Coba lagi.';
        } else {
          message = e.message ?? 'Gagal login dengan Google.';
        }
        _showErrorDialog('Google Sign-In Gagal', message);
      }
    } catch (e) {
      if (mounted) {
        _showErrorDialog('Google Sign-In Gagal', e.toString());
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // --- Navigasi ke Home ---
  void _navigateToHome(String uid, String displayName) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(uid: uid, displayName: displayName),
      ),
    );
  }

  // --- Dialog Error ---
  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black87,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        title: Text(
          title,
          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
        ),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK', style: TextStyle(color: Color(0xFF10B981))),
          ),
        ],
      ),
    );
  }

  // --- Dialog Informasi ---
  void _showInfoDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black87,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF10B981), width: 1),
        ),
        title: Text(
          title,
          style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold),
        ),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              if (!isLoginMode) {
                setState(() => isLoginMode = true);
              }
            },
            child: const Text('OK', style: TextStyle(color: Color(0xFF10B981))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.shield, size: 80, color: Color(0xFF10B981)),
                const SizedBox(height: 20),
                Text(
                  isLoginMode ? "SYSTEM LOGIN" : "HUNTER REGISTRATION",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2),
                ),
                const SizedBox(height: 10),
                Text(
                  isLoginMode ? "Welcome back, Hunter. Enter your credentials." : "Initialize your profile to join the system.",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 40),

                // Field Nama (hanya saat Sign Up)
                if (!isLoginMode) ...[
                  _buildTextField(
                    controller: _nameController,
                    icon: Icons.person,
                    hint: "Hunter Name",
                  ),
                  const SizedBox(height: 15),
                ],

                // Field Email
                _buildTextField(
                  controller: _emailController,
                  icon: Icons.email,
                  hint: "Email Address",
                ),
                const SizedBox(height: 15),

                // Field Password (hanya muncul di mode Login, saat Sign Up password tetap ada)
                _buildTextField(
                  controller: _passwordController,
                  icon: Icons.lock,
                  hint: "Password",
                  isPassword: true,
                ),
                const SizedBox(height: 8),

                // Tombol Lupa Password (hanya di mode Login)
                if (isLoginMode) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: isLoading ? null : _resetPassword,
                      child: const Text(
                        'Forgot Password?',
                        style: TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),

                // Tombol Aksi
                isLoading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
                    : ElevatedButton(
                        onPressed: () {
                          if (isLoginMode) {
                            _signInWithEmail();
                          } else {
                            _signUpWithEmail();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          isLoginMode ? "ACCESS SYSTEM" : "INITIALIZE SYSTEM",
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black, letterSpacing: 2),
                        ),
                      ),
                const SizedBox(height: 20),

                // Toggle Login / Sign Up
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(isLoginMode ? "Don't have an account? " : "Already a Hunter? ", style: const TextStyle(color: Colors.grey)),
                    GestureDetector(
                      onTap: () => setState(() => isLoginMode = !isLoginMode),
                      child: Text(
                        isLoginMode ? "Sign Up" : "Log In",
                        style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                
                // Divider OR
                const Row(
                  children: [
                    Expanded(child: Divider(color: Colors.white24)),
                    Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text("OR CONNECT WITH", style: TextStyle(color: Colors.white54, fontSize: 12, letterSpacing: 1))),
                    Expanded(child: Divider(color: Colors.white24)),
                  ],
                ),
                const SizedBox(height: 25),

                // Tombol Google Full Width
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: isLoading ? null : _signInWithGoogle,
                    icon: const Icon(Icons.g_mobiledata, color: Colors.white, size: 28),
                    label: const Text("Google", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFdb4437),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool isPassword = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: isPassword && !isPasswordVisible,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFF111111),
        prefixIcon: Icon(icon, color: const Color(0xFF10B981)),
        suffixIcon: isPassword
            ? IconButton(
                icon: Icon(isPasswordVisible ? Icons.visibility : Icons.visibility_off, color: Colors.grey),
                onPressed: () => setState(() => isPasswordVisible = !isPasswordVisible),
              )
            : null,
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white30),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF10B981))),
      ),
    );
  }
}

// ==================== 4. HOME SCREEN ====================
class HomeScreen extends StatefulWidget {
  final String uid;
  final String displayName;

  const HomeScreen({super.key, required this.uid, required this.displayName});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late String playerName;
  String rank = "E - Awakening";
  int level = 1;
  int currentExp = 0;
  int expToNextLevel = 100;
  int totalExp = 0;
  int streak = 0;

  bool isAiLoading = false;
  bool isDbLoading = true;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    playerName = widget.displayName;
    _loadHunterData();
  }

  Future<void> _loadHunterData() async {
    try {
      final doc = await _firestore.collection('users').doc(widget.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          rank = data['rank'] ?? 'E - Awakening';
          level = data['level'] ?? 1;
          currentExp = data['currentExp'] ?? 0;
          expToNextLevel = data['expToNextLevel'] ?? 100;
          totalExp = data['totalExp'] ?? 0;
          streak = data['streak'] ?? 0;
          playerName = data['displayName'] ?? playerName;
          isDbLoading = false;
        });
      } else {
        await _firestore.collection('users').doc(widget.uid).set({
          'displayName': playerName,
          'rank': rank,
          'level': level,
          'currentExp': currentExp,
          'expToNextLevel': expToNextLevel,
          'totalExp': totalExp,
          'streak': streak,
          'restModeActive': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
        setState(() => isDbLoading = false);
      }
    } catch (e) {
      debugPrint('Error load data: $e');
      setState(() => isDbLoading = false);
    }
  }

  Future<void> _saveHunterDataToCloud() async {
    await _firestore.collection('users').doc(widget.uid).set({
      'level': level,
      'currentExp': currentExp,
      'expToNextLevel': expToNextLevel,
      'totalExp': totalExp,
      'rank': rank,
      'streak': streak,
      'displayName': playerName,
    }, SetOptions(merge: true));
  }

  Future<void> triggerSystemMessage() async {
    setState(() => isAiLoading = true);
    try {
      const apiKey = 'API KEY';
      final model = GenerativeModel(model: 'gemini-1.5-flash', apiKey: apiKey);
      final prompt = "Kamu adalah 'The System', AI pengawas RPG. Berikan 1 pesan peringatan/motivasi singkat untuk Hunter $playerName. Maks 2 kalimat.";
      final response = await model.generateContent([Content.text(prompt)]);
      setState(() => isAiLoading = false);
      _showSystemDialog(response.text ?? "Sistem gagal merespon.");
    } catch (e) {
      setState(() => isAiLoading = false);
      _showSystemDialog("Koneksi ke Sistem Pusat terputus.");
    }
  }

  void _showSystemDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black87,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF10B981))),
        title: const Text("SYSTEM MESSAGE", style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Acknowledge", style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> dailyQuests = [
    {"title": "Main Quest: Jalan 5000 Langkah", "exp": 50, "isDone": false, "icon": Icons.directions_walk},
    {"title": "Daily Quest: Minum Air 2 Liter", "exp": 20, "isDone": false, "icon": Icons.water_drop},
    {"title": "Plank Quest: Bertahan 1 Menit", "exp": 40, "isDone": false, "icon": Icons.fitness_center},
  ];

  void addExp(int amount) {
    setState(() {
      currentExp += amount;
      totalExp += amount;
      if (currentExp >= expToNextLevel) {
        level++;
        currentExp -= expToNextLevel;
        expToNextLevel = (expToNextLevel * 1.5).toInt();
        _updateRank();
      }
    });
    _saveHunterDataToCloud();
  }

  void _updateRank() {
    if (totalExp >= 75000) rank = 'S - National Legend';
    else if (totalExp >= 35000) rank = 'A - Master';
    else if (totalExp >= 15000) rank = 'B - Elite';
    else if (totalExp >= 5000) rank = 'C - Hardy';
    else if (totalExp >= 1000) rank = 'D - Novice';
    else rank = 'E - Awakening';
  }

  void completeQuest(int index) {
  if (!dailyQuests[index]["isDone"]) {
    if (index == 0) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => QuestWalkScreen(
        uid: widget.uid,
        targetSteps: 5000,
        expReward: 50,
        questId: 'walking',
        onSuccess: () {
          setState(() {
            dailyQuests[index]["isDone"] = true;
            addExp(dailyQuests[index]["exp"] as int);
          });
        },
      ),
    ),
  );

    } else if (index == 2) {
      // Plank Quest
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PlankQuestScreen(
            onSuccess: () {
              setState(() {
                dailyQuests[index]["isDone"] = true;
                addExp(dailyQuests[index]["exp"] as int);
              });
            },
          ),
        ),
      );
    } else {
      // Quest lain (Hydration dll)
      setState(() {
        dailyQuests[index]["isDone"] = true;
        addExp(dailyQuests[index]["exp"] as int);
      });
    }
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.person, color: Color(0xFF10B981), size: 28),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProfileScreen(uid: widget.uid),
              ),
            );
          },
        ),
        title: const Text('FitTask System', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          isAiLoading
              ? const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Color(0xFF10B981), strokeWidth: 2)),
                )
              : IconButton(
                  icon: const Icon(Icons.remove_red_eye, color: Color(0xFF10B981), size: 28),
                  onPressed: triggerSystemMessage,
                ),
        ],
      ),
      body: isDbLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3), width: 2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(playerName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                            Text("Lv. $level", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text("Rank: $rank", style: const TextStyle(color: Colors.amber, fontStyle: FontStyle.italic)),
                        const SizedBox(height: 20),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: currentExp / expToNextLevel,
                            minHeight: 10,
                            backgroundColor: Colors.white10,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text("EXP: $currentExp / $expToNextLevel", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text("Daily Quests", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white70)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: dailyQuests.length,
                      itemBuilder: (context, index) {
                        final quest = dailyQuests[index];
                        final isDone = quest["isDone"];
                        return Card(
                          color: isDone ? Colors.black : const Color(0xFF111111),
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: isDone ? Colors.transparent : const Color(0xFF10B981).withOpacity(0.2)),
                          ),
                          child: ListTile(
                            leading: Icon(quest["icon"], color: isDone ? Colors.grey : const Color(0xFF10B981)),
                            title: Text(
                              quest["title"],
                              style: TextStyle(
                                decoration: isDone ? TextDecoration.lineThrough : null,
                                color: isDone ? Colors.grey : Colors.white,
                              ),
                            ),
                            trailing: isDone
    ? const Icon(Icons.check_circle, color: Colors.green)
    : ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: index == 0 
              ? Colors.blue // warna untuk tombol Detail
              : (index == 2 ? Colors.redAccent : const Color(0xFF10B981)),
        ),
        onPressed: () {
          if (index == 0) {
            // Walking Quest -> buka halaman detail
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => QuestWalkScreen(
                  uid: widget.uid,
                  targetSteps: 5000,
                  expReward: 50,
                  questId: 'walking',
                  onSuccess: () {
                    // Dipanggil saat quest selesai di dalam QuestWalkScreen
                    setState(() {
                      dailyQuests[index]["isDone"] = true;
                      addExp(dailyQuests[index]["exp"] as int);
                    });
                  },
                ),
              ),
            );
          } else if (index == 2) {
            // Plank Quest
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PlankQuestScreen(
                  onSuccess: () {
                    setState(() {
                      dailyQuests[index]["isDone"] = true;
                      addExp(dailyQuests[index]["exp"] as int);
                    });
                  },
                ),
              ),
            );
          } else {
            // Quest lain langsung selesai
            setState(() {
              dailyQuests[index]["isDone"] = true;
              addExp(dailyQuests[index]["exp"] as int);
            });
          }
        },
        child: Text(
          index == 0 ? "Detail" : (index == 2 ? "Mulai Plank" : "Selesaikan"),
          style: TextStyle(
            color: index == 0 ? Colors.white : (index == 2 ? Colors.white : Colors.black),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// ==================== 5. PLANK QUEST SCREEN ====================
class PlankQuestScreen extends StatefulWidget {
  final VoidCallback onSuccess;
  const PlankQuestScreen({super.key, required this.onSuccess});

  @override
  State<PlankQuestScreen> createState() => _PlankQuestScreenState();
}

class _PlankQuestScreenState extends State<PlankQuestScreen> {
  int plankTimeLeft = 60;
  int focusTimeLeft = 7;
  Timer? mainTimer;
  Timer? focusTimer;
  bool isStarted = false;
  bool isFocusCheckActive = false;
  double xPos = 0.0, yPos = 0.0;
  final Random random = Random();

  void startPlank() {
    setState(() => isStarted = true);
    mainTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (plankTimeLeft > 0) {
        setState(() {
          plankTimeLeft--;
          if (!isFocusCheckActive && plankTimeLeft % 12 == 0 && plankTimeLeft > 5) triggerFocusCheck();
        });
      } else {
        timer.cancel();
        showResultDialog(true);
      }
    });
  }

  void triggerFocusCheck() {
    setState(() {
      isFocusCheckActive = true;
      focusTimeLeft = 7;
      xPos = (random.nextDouble() * 1.6) - 0.8;
      yPos = (random.nextDouble() * 1.6) - 0.8;
    });
    focusTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (focusTimeLeft > 0) {
        setState(() => focusTimeLeft--);
      } else {
        timer.cancel();
        mainTimer?.cancel();
        showResultDialog(false);
      }
    });
  }

  void onFocusCheckTapped() {
    setState(() {
      isFocusCheckActive = false;
      focusTimer?.cancel();
    });
  }

  void showResultDialog(bool isSuccess) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black,
        title: Text(
          isSuccess ? "QUEST CLEAR!" : "QUEST FAILED",
          style: TextStyle(color: isSuccess ? const Color(0xFF10B981) : Colors.redAccent),
        ),
        content: Text(
          isSuccess ? "Kamu berhasil bertahan!" : "Gagal fokus!",
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
              if (isSuccess) widget.onSuccess();
            },
            child: const Text("OK", style: TextStyle(color: Color(0xFF10B981))),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    mainTimer?.cancel();
    focusTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("PLANK QUEST", style: TextStyle(fontSize: 24, letterSpacing: 4, color: Colors.grey)),
                Text("${plankTimeLeft}s", style: const TextStyle(fontSize: 80, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                const SizedBox(height: 40),
                if (!isStarted)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                    ),
                    onPressed: startPlank,
                    child: const Text("MULAI", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
          if (isFocusCheckActive)
            Align(
              alignment: Alignment(xPos, yPos),
              child: GestureDetector(
                onTap: onFocusCheckTapped,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                  child: Text(
                    "$focusTimeLeft",
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ==================== 6. PROFILE SCREEN ====================
class ProfileScreen extends StatefulWidget {
  final String uid;
  const ProfileScreen({super.key, required this.uid});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = true;
  String _playerName = 'Hunter';
  String _rank = 'E - Awakening';
  int _level = 1;
  int _currentExp = 0;
  int _expToNext = 100;
  int _totalExp = 0;
  int _streak = 0;
  bool _restModeActive = false;
  DateTime? _joinDate;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final doc = await _firestore.collection('users').doc(widget.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _playerName = data['displayName'] ?? 'Hunter';
          _rank = data['rank'] ?? 'E - Awakening';
          _level = data['level'] ?? 1;
          _currentExp = data['currentExp'] ?? 0;
          _expToNext = data['expToNextLevel'] ?? 100;
          _totalExp = data['totalExp'] ?? 0;
          _streak = data['streak'] ?? 0;
          _restModeActive = data['restModeActive'] ?? false;
          _joinDate = (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
          _isLoading = false;
        });
      } else {
        await _firestore.collection('users').doc(widget.uid).set({
          'displayName': 'Hunter',
          'rank': 'E - Awakening',
          'level': 1,
          'currentExp': 0,
          'expToNextLevel': 100,
          'totalExp': 0,
          'streak': 0,
          'restModeActive': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
        _loadProfile();
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat profil: $e')),
      );
    }
  }

  Future<void> _toggleRestMode(bool value) async {
    try {
      await _firestore.collection('users').doc(widget.uid).update({
        'restModeActive': value,
      });
      setState(() => _restModeActive = value);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(value ? 'Rest Mode diaktifkan' : 'Rest Mode dinonaktifkan')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal update Rest Mode: $e')),
      );
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black87,
        title: const Text('Hapus Akun?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Semua data Anda akan dihapus permanen. Yakin?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await _firestore.collection('users').doc(widget.uid).delete();
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) await user.delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Akun berhasil dihapus')),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal hapus akun: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hunter Profile', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [const Color(0xFF10B981).withOpacity(0.2), Colors.black],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4), width: 2),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF10B981).withOpacity(0.3),
                            border: Border.all(color: const Color(0xFF10B981), width: 2),
                          ),
                          child: const Icon(Icons.person, size: 50, color: Color(0xFF10B981)),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_playerName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text('Rank: ', style: TextStyle(color: Colors.grey[400])),
                                  Text(_rank, style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontStyle: FontStyle.italic)),
                                ],
                              ),
                              Row(
                                children: [
                                  Text('Level: ', style: TextStyle(color: Colors.grey[400])),
                                  Text('$_level', style: const TextStyle(color: Colors.white)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: _currentExp / _expToNext,
                                  minHeight: 8,
                                  backgroundColor: Colors.white10,
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                              Text('EXP: $_currentExp / $_expToNext', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('Hunter Statistics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _statCard('Total EXP', '$_totalExp', Icons.stars),
                      _statCard('Streak', '$_streak days', Icons.local_fire_department),
                      _statCard('Bergabung', _joinDate != null ? '${_joinDate!.day}/${_joinDate!.month}/${_joinDate!.year}' : '-', Icons.calendar_today),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Card(
                    color: const Color(0xFF111111),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: SwitchListTile(
                      title: const Text('AI Rest Mode', style: TextStyle(color: Colors.white)),
                      subtitle: const Text('Bekukan penalti saat cedera/sakit', style: TextStyle(color: Colors.grey)),
                      value: _restModeActive,
                      onChanged: _toggleRestMode,
                      activeColor: const Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: const Color(0xFF111111),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: const Icon(Icons.logout, color: Colors.white70),
                      title: const Text('Logout', style: TextStyle(color: Colors.white)),
                      onTap: _logout,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: const Color(0xFF111111),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: const Icon(Icons.delete_forever, color: Colors.redAccent),
                      title: const Text('Hapus Akun', style: TextStyle(color: Colors.redAccent)),
                      onTap: _deleteAccount,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF111111),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF10B981), size: 24),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}