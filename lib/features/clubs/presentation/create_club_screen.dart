import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    final normalized = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+

  void _onNameChanged(String value) {
    if (!_slugEdited) _slug.text = _toSlug(value);
    setState(() {});
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final slug = _slug.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Club name must contain at least 2 characters.');
      return;
    }
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug) || slug.length < 3) {
      setState(() => _error = 'Website address must use 3–48 lowercase letters, numbers or hyphens.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ClubRepository(
        FirebaseFirestore.instance,
        FirebaseAuth.instance,
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      ).createClub(name: name, slug: slug);
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: result.slug));
      context.go('/dashboard');
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'already-exists' => 'This website address is already in use. Choose another.',
        'failed-precondition' => 'Firebase App Check or project setup is not complete.',
        'unauthenticated' => 'Your session has expired. Sign in again.',
        'permission-denied' => 'The request was blocked by Firebase security.',
        _ => error.message ?? 'Could not create club.',
      });
    } catch (error) {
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
              Text('Create your club workspace', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('You will become the club owner. You can invite administrators and coaches later.'),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: _onNameChanged,
                decoration: const InputDecoration(labelText: 'Club name', hintText: 'e.g. Prizren Football Club'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _slug,
                onChanged: (_) => setState(() => _slugEdited = true),
                decoration: const InputDecoration(
                  labelText: 'Website address',
                  prefixText: 'clubos.app/',
                  helperText: '3–48 lowercase letters, numbers or hyphens.',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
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
), '');
    return normalized.length > 48 ? normalized.substring(0, 48).replaceAll(RegExp(r'-+

  void _onNameChanged(String value) {
    if (!_slugEdited) _slug.text = _toSlug(value);
    setState(() {});
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final slug = _slug.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Club name must contain at least 2 characters.');
      return;
    }
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug) || slug.length < 3) {
      setState(() => _error = 'Website address must use 3–48 lowercase letters, numbers or hyphens.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ClubRepository(
        FirebaseFirestore.instance,
        FirebaseAuth.instance,
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      ).createClub(name: name, slug: slug);
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: result.slug));
      context.go('/dashboard');
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'already-exists' => 'This website address is already in use. Choose another.',
        'failed-precondition' => 'Firebase App Check or project setup is not complete.',
        'unauthenticated' => 'Your session has expired. Sign in again.',
        'permission-denied' => 'The request was blocked by Firebase security.',
        _ => error.message ?? 'Could not create club.',
      });
    } catch (error) {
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
              Text('Create your club workspace', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('You will become the club owner. You can invite administrators and coaches later.'),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: _onNameChanged,
                decoration: const InputDecoration(labelText: 'Club name', hintText: 'e.g. Prizren Football Club'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _slug,
                onChanged: (_) => setState(() => _slugEdited = true),
                decoration: const InputDecoration(
                  labelText: 'Website address',
                  prefixText: 'clubos.app/',
                  helperText: '3–48 lowercase letters, numbers or hyphens.',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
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
), '') : normalized;
  }

  void _onNameChanged(String value) {
    if (!_slugEdited) _slug.text = _toSlug(value);
    setState(() {});
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final slug = _slug.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Club name must contain at least 2 characters.');
      return;
    }
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug) || slug.length < 3) {
      setState(() => _error = 'Website address must use 3–48 lowercase letters, numbers or hyphens.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ClubRepository(
        FirebaseFirestore.instance,
        FirebaseAuth.instance,
        FirebaseFunctions.instanceFor(region: 'europe-west1'),
      ).createClub(name: name, slug: slug);
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: result.slug));
      context.go('/dashboard');
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error.code) {
        'already-exists' => 'This website address is already in use. Choose another.',
        'failed-precondition' => 'Firebase App Check or project setup is not complete.',
        'unauthenticated' => 'Your session has expired. Sign in again.',
        'permission-denied' => 'The request was blocked by Firebase security.',
        _ => error.message ?? 'Could not create club.',
      });
    } catch (error) {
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
              Text('Create your club workspace', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('You will become the club owner. You can invite administrators and coaches later.'),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: _onNameChanged,
                decoration: const InputDecoration(labelText: 'Club name', hintText: 'e.g. Prizren Football Club'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _slug,
                onChanged: (_) => setState(() => _slugEdited = true),
                decoration: const InputDecoration(
                  labelText: 'Website address',
                  prefixText: 'clubos.app/',
                  helperText: '3–48 lowercase letters, numbers or hyphens.',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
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
