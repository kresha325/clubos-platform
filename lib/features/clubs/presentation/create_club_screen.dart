import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/club_repository.dart';

class CreateClubScreen extends StatefulWidget {
  const CreateClubScreen({super.key});

  @override
  State<CreateClubScreen> createState() => _CreateClubScreenState();
}

class _CreateClubScreenState extends State<CreateClubScreen> {
  final _name = TextEditingController();
  final _slug = TextEditingController();
  bool _slugEdited = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    super.dispose();
  }

  String _toSlug(String value) {
    final normalized = value.toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (normalized.length <= 48) return normalized;
    return normalized.substring(0, 48).replaceAll(RegExp(r'-+$'), '');
  }

  void _onNameChanged(String value) {
    if (!_slugEdited) _slug.text = _toSlug(value);
    setState(() {});
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final slug = _slug.text.trim();
    if (name.length < 2 || name.length > 100) {
      setState(() => _error = 'Club name must contain 2–100 characters.');
      return;
    }
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug) ||
        slug.length < 3 || slug.length > 48) {
      setState(() => _error = 'Website address must use 3–48 lowercase letters, numbers or hyphens.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (kIsWeb) {
        try {
          final token = await FirebaseAppCheck.instance.getToken();
          if (token == null || token.isEmpty) {
            throw StateError('App Check token unavailable');
          }
        } catch (_) {
          if (mounted) setState(() => _error = 'Security verification failed. Refresh the page, check your connection and allow reCAPTCHA, then retry.');
          return;
        }
      }
      final repository = ClubRepository(
        FirebaseFirestore.instance,
        FirebaseAuth.instance,
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      );
      await repository.createClub(name: name, slug: slug);
      if (mounted) context.go('/dashboard');
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'already-exists' => 'This website address is already in use. Choose another.',
        'failed-precondition' => 'Please verify your email and try again.',
        'unauthenticated' => 'Your session has expired. Sign in again.',
        'permission-denied' => 'The request was blocked by Firebase security.',
        'internal' || 'not-found' || 'unavailable' => 'The club creation service is temporarily unavailable. Please try again shortly.',
        _ => error.message ?? 'Could not create club.',
      });
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = error.code == 'email-not-verified'
          ? 'Verify your email before creating a club.'
          : 'Your session could not be refreshed. Please sign in again.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not create club. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create a club')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Create your club workspace',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('You will become the club owner. You can invite administrators and coaches later.'),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: _onNameChanged,
                decoration: const InputDecoration(
                  labelText: 'Club name',
                  hintText: 'e.g. Prizren Football Club',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _slug,
                onChanged: (_) => setState(() => _slugEdited = true),
                decoration: const InputDecoration(
                  labelText: 'Website address',
                  prefixText: '/#/site/',
                  helperText: '3–48 lowercase letters, numbers or hyphens.',
                ),
              ),
              const SizedBox(height: 8),
              Text('Public website: clubos-platform-e4cef.web.app/#/site/${_slug.text}',
                  style: Theme.of(context).textTheme.bodySmall),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Creating club…' : 'Create club'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
