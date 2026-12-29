import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class WebsiteBuilderScreen extends StatefulWidget {
  const WebsiteBuilderScreen({required this.clubId, required this.initialName, super.key});
  final String clubId;
  final String initialName;

  @override
  State<WebsiteBuilderScreen> createState() => _WebsiteBuilderScreenState();
}

class _WebsiteBuilderScreenState extends State<WebsiteBuilderScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  final _tagline = TextEditingController();
  final _about = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _website = TextEditingController();
  final _facebook = TextEditingController();
  final _instagram = TextEditingController();
  bool _busy = false;
  String? _message;
  String? _error;
  bool _published = false;

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    try {
      final clubRef = FirebaseFirestore.instance.collection('clubs').doc(widget.clubId);
      final results = await Future.wait([
        clubRef.collection('website').doc('draft').get(),
        clubRef.get(),
      ]);
      final draft = results[0].data();
      final club = results[1].data();
      if (!mounted) return;
      if (draft != null) {
        _name.text = draft['name'] as String? ?? widget.initialName;
        _tagline.text = draft['tagline'] as String? ?? '';
        _about.text = draft['about'] as String? ?? '';
        _address.text = draft['address'] as String? ?? '';
        _phone.text = draft['phone'] as String? ?? '';
        _email.text = draft['email'] as String? ?? '';
        _website.text = draft['website'] as String? ?? '';
        _facebook.text = draft['facebook'] as String? ?? '';
        _instagram.text = draft['instagram'] as String? ?? '';
      }
      setState(() => _published = club?['websitePublished'] == true);
    } catch (_) {
      // The form remains usable; save/publish will surface permission errors.
    }
  }

  @override
  void dispose() {
    for (final controller in [_name, _tagline, _about, _address, _phone, _email, _website, _facebook, _instagram]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _content => {
    'name': _name.text.trim(),
    'tagline': _tagline.text.trim(),
    'about': _about.text.trim(),
    'address': _address.text.trim(),
    'phone': _phone.text.trim(),
    'email': _email.text.trim(),
    'website': _website.text.trim(),
    'facebook': _facebook.text.trim(),
    'instagram': _instagram.text.trim(),
  };

  Future<void> _call(String action) async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final functions = FirebaseFunctions.instanceFor(region: 'europe-west1');
      if (action == 'save') {
        await functions.httpsCallable('saveClubWebsiteDraft').call({
          'clubId': widget.clubId,
          'content': _content,
        });
        if (mounted) setState(() => _message = 'Draft saved successfully.');
      } else if (action == 'publish') {
        await functions.httpsCallable('publishClubWebsite').call({'clubId': widget.clubId});
        if (mounted) setState(() {
          _published = true;
          _message = 'Website published successfully.';
        });
      } else {
        await functions.httpsCallable('unpublishClubWebsite').call({'clubId': widget.clubId});
        if (mounted) setState(() {
          _published = false;
          _message = 'Website unpublished.';
        });
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _error = error.message ?? 'Request failed.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not complete the request.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String label, TextEditingController controller, {int lines = 1, TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        maxLines: lines,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Website builder')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Club identity', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              _field('Club name', _name),
              _field('Tagline', _tagline),
              _field('About the club', _about, lines: 5),
              const SizedBox(height: 8),
              Text('Contact details', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              _field('Address', _address),
              _field('Phone', _phone, keyboard: TextInputType.phone),
              _field('Public email', _email, keyboard: TextInputType.emailAddress),
              _field('Website URL', _website, keyboard: TextInputType.url),
              const SizedBox(height: 8),
              Text('Social media', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              _field('Facebook URL', _facebook, keyboard: TextInputType.url),
              _field('Instagram URL', _instagram, keyboard: TextInputType.url),
              if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              if (_message != null) Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message!),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : () => _call('save'),
                child: Text(_busy ? 'Please wait…' : 'Save draft'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: _busy ? null : () => _call(_published ? 'unpublish' : 'publish'),
                child: Text(_published ? 'Unpublish website' : 'Publish website'),
              ),
              const SizedBox(height: 12),
              const Text('Only owners and administrators can publish or unpublish. Editors can save drafts.'),
            ],
          ),
        ),
      ),
    );
  }
}
