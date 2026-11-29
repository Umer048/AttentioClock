import 'package:flutter/material.dart';
import '../main.dart';

class AlarmDismissedScreen extends StatelessWidget {
  final int attempts;
  const AlarmDismissedScreen({super.key, required this.attempts});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(35),
                decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2)),
                child: const Icon(Icons.check,
                    size: 80, color: AppColors.textWhite),
              ),
              const SizedBox(height: 40),
              const Text("Alarm Dismissed",
                  style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textWhite,
                      letterSpacing: 1.5)),
              const SizedBox(height: 15),
              const Text(
                  "You read and understood today's passage.\nHave a focused and blessed morning.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.textMuted, fontSize: 16, height: 1.5)),
              const SizedBox(height: 50),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.3))),
                child: Column(
                  children: [
                    Text("$attempts",
                        style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textWhite)),
                    const Text("Attempts",
                        style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 14,
                            letterSpacing: 1.2)),
                  ],
                ),
              ),
              const SizedBox(height: 60),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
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
