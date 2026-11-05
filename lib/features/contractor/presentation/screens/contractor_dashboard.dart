import 'package:flutter/material.dart';
import 'package:amarati/features/auth/presentation/screens/login_screen.dart';
import 'package:amarati/features/dashboard/presentation/screens/office_overview.dart';

class ContractorDashboard extends StatelessWidget {
  const ContractorDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return ProjectShell(
      role: AmRole.contractor,
      onBack: () => Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      ),
    );
  }
}