import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ClubWorkspaceScreen extends StatelessWidget {
  const ClubWorkspaceScreen({required this.clubId, super.key});

  final String clubId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Club workspace')),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseFirestore.instance.collection('clubs').doc(clubId).get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('Club not found or access denied.'));
          }
          final data = snapshot.data!.data()!;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(data['name'] as String? ?? 'Club', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              SelectableText('Website address: https://clubos-platform-e4cef.web.app/#/site/${data['slug'] ?? ''}'),
              if (data['websitePublished'] == true)
                Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                  onPressed: () => context.push('/site/${data['slug']}'),
                  icon: const Icon(Icons.open_in_new), label: const Text('View published website'),
                )),
              const SizedBox(height: 24),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.web),
                  title: const Text('Website builder'),
                  subtitle: const Text('Edit club information and publish the public website.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/website?name=' + Uri.encodeComponent(data['name'] as String? ?? '')),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: const Text('Teams & categories'),
                  subtitle: const Text('Create and manage U7–U21, senior and women teams.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/teams'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.leaderboard_outlined),
                  title: const Text('Multi-club leagues'),
                  subtitle: const Text('Create leagues, register teams, schedule fixtures and manage standings.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/leagues'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.emoji_events_outlined),
                  title: const Text('Seasons & league table'),
                  subtitle: const Text('Create seasons and calculate standings from completed fixtures.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/seasons'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.query_stats_outlined),
                  title: const Text('Player performance'),
                  subtitle: const Text('Track match appearances, minutes, goals, assists and cards.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/performance'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.sports_score_outlined),
                  title: const Text('Matches & results'),
                  subtitle: const Text('Schedule fixtures and record official team scores.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/matches'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Coach profiles'),
                  subtitle: const Text('Manage qualifications, biography and coaching licenses.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/coaches'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.fact_check_outlined),
                  title: const Text('Training attendance'),
                  subtitle: const Text('Record present, absent, excused and late players.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/attendance'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: const Text('Coaches & training'),
                  subtitle: const Text('Assign coaches and schedule team training sessions.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/training'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person_add_alt_1_outlined),
                  title: const Text('Players & roster'),
                  subtitle: const Text('Register players and manage private club roster records.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/players'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.group_add_outlined),
                  title: const Text('Invite members'),
                  subtitle: const Text('Invite administrators, editors and coaches.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/invite'),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: const Text('Members & permissions'),
                  subtitle: const Text('Manage roles, access and pending invitations.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/clubs/$clubId/members'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
