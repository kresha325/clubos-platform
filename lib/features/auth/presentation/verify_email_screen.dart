import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _busy = false;
  String? _message;

  Future<void> _checkVerification() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      final user = FirebaseAuth.instance.currentUser;
      if (user?.emailVerified == true) {
        await user!.getIdToken(true);
        if (mounted) context.go('/dashboard');
      } else if (mounted) {
        setState(() => _message = 'Email is not verified yet. Check your inbox and spam folder.');
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not refresh account status. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      if (mounted) setState(() => _message = 'Verification email sent again.');
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Could not send verification email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify email'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (context.mounted) context.go('/sign-in');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.mark_email_unread_outlined, size: 56),
                const SizedBox(height: 16),
                Text('Verify your email', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text('We sent a verification link to $email. Open it, then return here.'),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _checkVerification,
                  child: Text(_busy ? 'Checking…' : 'I have verified my email'),
                ),
                TextButton(
                  onPressed: _busy ? null : _resend,
                  child: const Text('Resend verification email'),
                ),
                if (_message != null) Text(_message!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
