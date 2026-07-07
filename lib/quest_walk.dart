import 'package:flutter/material.dart';
import 'package:pedometer/pedometer.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class QuestWalkScreen extends StatefulWidget {
  final String uid;
  final int targetSteps;
  final int expReward;
  final VoidCallback onSuccess;

  const QuestWalkScreen({
    super.key,
    required this.uid,
    required this.targetSteps,
    required this.expReward,
    required this.onSuccess,
  });

  @override
  State<QuestWalkScreen> createState() => _QuestWalkScreenState();
}

class _QuestWalkScreenState extends State<QuestWalkScreen> {
  // Pedometer
  late Stream<StepCount> _stepCountStream;
  late Stream<PedestrianStatus> _pedestrianStatusStream;
  String _pedestrianStatus = '?';
  int _currentSteps = 0;
  int _startSteps = 0;
  bool _isListening = false;

  // Status Quest
  bool _isCompleted = false;
  bool _isClaiming = false;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _initPedometer();
  }

  // --- Inisialisasi Pedometer ---
  void _initPedometer() {
    try {
      _stepCountStream = Pedometer.stepCountStream;
      _stepCountStream.listen(_onStepCount).onError(_onStepCountError);

      _pedestrianStatusStream = Pedometer.pedestrianStatusStream;
      _pedestrianStatusStream.listen(_onPedestrianStatus).onError(_onPedestrianStatusError);
    } catch (e) {
      debugPrint('Error init pedometer: $e');
    }
  }

  void _onStepCount(StepCount event) {
    if (!mounted) return;
    setState(() {
      if (!_isListening) {
        _isListening = true;
        _startSteps = event.steps;
      }
      _currentSteps = event.steps - _startSteps;
      _checkCompletion();
    });
  }

  void _onStepCountError(error) {
    debugPrint('Step count error: $error');
  }

  void _onPedestrianStatus(PedestrianStatus event) {
    if (!mounted) return;
    setState(() {
      _pedestrianStatus = event.status;
    });
  }

  void _onPedestrianStatusError(error) {
    debugPrint('Pedestrian status error: $error');
  }

  // --- Cek apakah target tercapai ---
  void _checkCompletion() {
    if (!_isCompleted && _currentSteps >= widget.targetSteps) {
      _isCompleted = true;
      _showCompletionDialog();
    }
  }

  // --- Dialog Selesai ---
  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black87,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF10B981), width: 2),
        ),
        title: const Text(
          '🎯 QUEST CLEAR!',
          style: TextStyle(
            color: Color(0xFF10B981),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Target langkah tercapai!',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 10),
            Text(
              '${_currentSteps} / ${widget.targetSteps} langkah',
              style: const TextStyle(
                color: Colors.amber,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'EXP +${widget.expReward}',
              style: const TextStyle(
                color: Color(0xFF10B981),
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _claimReward,
            child: const Text(
              'KLAIM EXP',
              style: TextStyle(
                color: Color(0xFF10B981),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Klaim EXP ---
  Future<void> _claimReward() async {
    if (_isClaiming) return;
    setState(() => _isClaiming = true);

    try {
      // Update EXP di Firestore
      final userDoc = await _firestore.collection('users').doc(widget.uid).get();
      if (userDoc.exists) {
        final data = userDoc.data()!;
        int currentExp = data['currentExp'] ?? 0;
        int totalExp = data['totalExp'] ?? 0;
        int level = data['level'] ?? 1;
        int expToNext = data['expToNextLevel'] ?? 100;

        currentExp += widget.expReward;
        totalExp += widget.expReward;

        // Cek level up
        while (currentExp >= expToNext) {
          level++;
          currentExp -= expToNext;
          expToNext = (expToNext * 1.5).toInt();
        }

        // Update rank
        String rank = _getRank(totalExp);

        await _firestore.collection('users').doc(widget.uid).update({
          'currentExp': currentExp,
          'totalExp': totalExp,
          'level': level,
          'expToNextLevel': expToNext,
          'rank': rank,
        });

        // Tandai quest selesai di dailyQuests (callback)
        widget.onSuccess();

        // Tutup dialog
        if (mounted) {
          Navigator.pop(context);
          Navigator.pop(context); // Tutup halaman quest
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Quest selesai! EXP berhasil diklaim!'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal klaim EXP: $e')),
      );
    } finally {
      setState(() => _isClaiming = false);
    }
  }

  // --- Helper get rank ---
  String _getRank(int totalExp) {
    if (totalExp >= 75000) return 'S - National Legend';
    if (totalExp >= 35000) return 'A - Master';
    if (totalExp >= 15000) return 'B - Elite';
    if (totalExp >= 5000) return 'C - Hardy';
    if (totalExp >= 1000) return 'D - Novice';
    return 'E - Awakening';
  }

  @override
  void dispose() {
    _stepCountStream.drain();
    _pedestrianStatusStream.drain();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _currentSteps / widget.targetSteps;
    final isTargetReached = _currentSteps >= widget.targetSteps;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Walking Quest', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Icon & Title
            const Icon(Icons.directions_walk, size: 80, color: Color(0xFF10B981)),
            const SizedBox(height: 16),
            const Text(
              'WALKING QUEST',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Target: ${widget.targetSteps} langkah',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 16),
            ),
            const SizedBox(height: 30),

            // Status Pedestrian
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _pedestrianStatus == 'walking'
                        ? Icons.directions_walk
                        : Icons.accessibility_new,
                    color: _pedestrianStatus == 'walking'
                        ? const Color(0xFF10B981)
                        : Colors.grey,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _pedestrianStatus == 'walking'
                        ? '🟢 Sedang berjalan...'
                        : '⚪ Belum terdeteksi gerakan',
                    style: TextStyle(
                      color: _pedestrianStatus == 'walking'
                          ? const Color(0xFF10B981)
                          : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Step Counter
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isTargetReached
                      ? const Color(0xFF10B981)
                      : Colors.grey.withOpacity(0.2),
                  width: 2,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    '$_currentSteps',
                    style: TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.bold,
                      color: isTargetReached
                          ? const Color(0xFF10B981)
                          : Colors.white,
                    ),
                  ),
                  const Text(
                    'LANGKAH',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress > 1.0 ? 1.0 : progress,
                      minHeight: 12,
                      backgroundColor: Colors.white10,
                      color: isTargetReached
                          ? const Color(0xFF10B981)
                          : Colors.amber,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${(progress * 100).clamp(0.0, 100.0).toStringAsFixed(1)}%',
                    style: const TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Info EXP
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF10B981).withOpacity(0.2),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Reward EXP:',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  Text(
                    '+${widget.expReward} EXP',
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Tombol aksi (hanya jika target belum tercapai)
            if (!isTargetReached)
              ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Mulai berjalan untuk memulai quest! 🚶'),
                      backgroundColor: Color(0xFF10B981),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'MULAI BERJALAN',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 2,
                  ),
                ),
              ),

            if (isTargetReached)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF10B981)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, color: Color(0xFF10B981)),
                    SizedBox(width: 8),
                    Text(
                      'Target tercapai! Klik "KLAIM EXP" di dialog',
                      style: TextStyle(color: Color(0xFF10B981)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}