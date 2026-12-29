import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../clubs/data/club_repository.dart';
import '../../clubs/domain/club.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final repository = ClubRepository(
      FirebaseFirestore.instance,
      FirebaseAuth.instance,
      FirebaseFunctions.instanceFor(region: 'europe-west1'),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('ClubOS'),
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
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: StreamBuilder<List<Club>>(
              stream: repository.watchMyClubs(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Could not load your clubs. Check your connection and permissions.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final clubs = snapshot.data ?? const <Club>[];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dashboard', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text(user?.email ?? 'No authenticated user'),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Your clubs', style: Theme.of(context).textTheme.titleLarge),
                        ),
                        FilledButton.icon(
                          onPressed: () => context.push('/clubs/create'),
                          icon: const Icon(Icons.add),
                          label: const Text('Create club'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (clubs.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.sports_soccer, size: 42),
                              const SizedBox(height: 12),
                              Text('No clubs yet', style: Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 8),
                              const Text('Create your first club workspace to start building its website and managing its team.'),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: () => context.push('/clubs/create'),
                                child: const Text('Create your first club'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.separated(
                          itemCount: clubs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final club = clubs[index];
                            return Card(
                              child: ListTile(
                                leading: const CircleAvatar(child: Icon(Icons.shield_outlined)),
                                title: Text(club.name),
                                subtitle: Text('clubos.app/${club.slug}'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => context.push('/clubs/${club.id}'),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
