import 'package:flutter/material.dart';
import 'package:amarati/features/auth/presentation/screens/login_screen.dart';
import 'package:amarati/features/dashboard/presentation/screens/office_overview.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return OfficeOverview(
      onBack: () => Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      ),
    );
  }
}