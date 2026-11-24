import 'package:flutter/material.dart';
import '../main.dart'; // For AppColors

class AlarmDismissedScreen extends StatelessWidget {
  final int attempts;
  const AlarmDismissedScreen({super.key, required this.attempts});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.maroon,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(35),
                decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.15), // FIXED
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold, width: 2)
                ),
                child: const Icon(Icons.check, size: 80, color: AppColors.gold),
              ),
              const SizedBox(height: 40),
              const Text("Alarm Dismissed", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppColors.gold, letterSpacing: 1.5)),
              const SizedBox(height: 15),
              const Text("You read and understood today's passage.\nHave a focused and blessed morning.", textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5)),
              const SizedBox(height: 50),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1), // FIXED
                    borderRadius: BorderRadius.circular(20)
                ),
                child: Column(
                  children: [
                    Text("$attempts", style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: AppColors.gold)),
                    const Text("Attempts", style: TextStyle(color: Colors.white70, fontSize: 14, letterSpacing: 1.2)),
                  ],
                ),
              ),
              const SizedBox(height: 60),
              SizedBox(
                width: double.infinity, height: 60,
                child: ElevatedButton(
                  onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.maroon),
                  child: const Text("BACK TO ALARMS"),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}