import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class PublicClubSiteScreen extends StatelessWidget {
  const PublicClubSiteScreen({required this.slug, super.key});
  final String slug;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseFirestore.instance.collection('publicSites').doc(slug).get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data?.data();
          if (snapshot.hasError || data == null || data['published'] != true) {
            return const Center(child: Text('This club website is unavailable.'));
          }
          final name = data['name'] as String? ?? 'Sports club';
          final tagline = data['tagline'] as String? ?? '';
          final about = data['about'] as String? ?? '';
          final address = data['address'] as String? ?? '';
          final phone = data['phone'] as String? ?? '';
          final email = data['email'] as String? ?? '';
          final website = data['website'] as String? ?? '';
          final facebook = data['facebook'] as String? ?? '';
          final instagram = data['instagram'] as String? ?? '';
          return SelectionArea(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 260,
                  flexibleSpace: FlexibleSpaceBar(
                    title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    background: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF102A43), Color(0xFF197278)],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.sports_soccer, size: 92, color: Colors.white70),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (tagline.isNotEmpty) Text(tagline, style: Theme.of(context).textTheme.headlineSmall),
                            const SizedBox(height: 28),
                            Text('About the club', style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 10),
                            Text(about.isEmpty ? 'Club information will be added soon.' : about),
                            const SizedBox(height: 32),
                            Text('Contact', style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 12),
                            if (address.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.location_on_outlined), title: Text(address)),
                            if (phone.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_outlined), title: Text(phone)),
                            if (email.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.email_outlined), title: Text(email)),
                            if (website.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.language), title: Text(website)),
                            if (facebook.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.facebook), title: Text(facebook)),
                            if (instagram.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.camera_alt_outlined), title: Text(instagram)),
                            const SizedBox(height: 36),
                            const Divider(),
                            const Center(child: Text('Powered by ClubOS')),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
