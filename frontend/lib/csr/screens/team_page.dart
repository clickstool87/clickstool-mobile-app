import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import '../data/csr_repository.dart';
import 'csr_widgets.dart';

/// Admins only: who can use the dashboard. Add an email as a CSR or admin,
/// switch access on or off, or remove someone. Works for people who have
/// never used the Clicksone app too: they get an invite that turns into
/// access the first time they sign in here.
class TeamPage extends StatefulWidget {
  const TeamPage({required this.repository, required this.member, super.key});

  final CsrRepository repository;
  final CsrMember member;

  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  bool get _admin => widget.member.role == 'admin';

  // CSRs only see who is active now; admins see everyone and invites.
  late final Stream<List<TeamEntry>> _team = widget.repository.team(
    activeOnly: !_admin,
  );
  final _email = TextEditingController();
  final _name = TextEditingController();
  String _role = 'csr';
  bool _adding = false;

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    super.dispose();
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _add() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _say('Enter a valid email address.');
      return;
    }
    setState(() => _adding = true);
    try {
      final invited = await widget.repository.addTeamMember(
        email: email,
        name: _name.text,
        role: _role,
      );
      _email.clear();
      _name.clear();
      if (!invited) {
        _say(
          '$email already uses Clicksone: they can sign in here now with '
          'their Clicksone password.',
        );
      } else {
        await _sendInvite(email);
      }
    } on Exception {
      _say('Could not add $email. Please try again.');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _sendInvite(String email) async {
    final result = await widget.repository.sendInviteEmail(email);
    _say(switch (result) {
      InviteEmail.sent =>
        'Invite sent to $email. They open the link in the email to join.',
      InviteEmail.notEnabled =>
        'Invite saved, but invite emails are off in Firebase. Ask $email to '
            'open this dashboard and tap "New CSR? Set up your account".',
      InviteEmail.failed =>
        'Invite saved, but the email could not be sent. Try "Send again".',
    });
  }

  Future<void> _toggle(TeamEntry entry, bool active) async {
    try {
      await widget.repository.setTeamActive(entry, active);
      _say('${entry.name}: access ${active ? 'on' : 'off'}.');
    } on Exception {
      _say('Could not change ${entry.name}.');
    }
  }

  Future<void> _remove(TeamEntry entry) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${entry.name}?'),
        content: Text(
          '${entry.email} will no longer be able to open the CSR dashboard. '
          'Their Clicksone app account is not touched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await widget.repository.removeTeamMember(entry);
    } on Exception {
      _say('Could not remove ${entry.name}.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final form = Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Add a team member'),
          Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: wide
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.stretch,
            children: [
              _Grow(
                wide: wide,
                flex: 3,
                child: TextField(
                  key: const ValueKey('team-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                ),
              ),
              const SizedBox(width: 12, height: 12),
              _Grow(
                wide: wide,
                flex: 2,
                child: TextField(
                  key: const ValueKey('team-name'),
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Name (optional)',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
              ),
              const SizedBox(width: 12, height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'csr', label: Text('CSR')),
                  ButtonSegment(value: 'admin', label: Text('Admin')),
                ],
                selected: {_role},
                onSelectionChanged: (value) =>
                    setState(() => _role = value.first),
              ),
              const SizedBox(width: 12, height: 12),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  key: const ValueKey('team-add'),
                  onPressed: _adding ? null : _add,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Anyone can be added, even if they have never used the Clicksone '
            'app. New people choose their password on the sign-in page with '
            '"New CSR? Set up your account".',
            style: TextStyle(color: ClicksoneColors.mutedText, fontSize: 12.5),
          ),
        ],
      ),
    );

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 16, vertical: 28),
      children: [
        if (_admin) ...[form, const SizedBox(height: 28)],
        StreamBuilder<List<TeamEntry>>(
          stream: _team,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Panel(
                child: EmptyNote(
                  'Could not load the team right now. Please try again.',
                ),
              );
            }
            final team = snapshot.data;
            if (team == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(
                  _admin
                      ? 'Team (${team.length})'
                      : 'Active team members (${team.length})',
                ),
                Panel(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      if (team.isEmpty) const EmptyNote('No one yet.'),
                      for (final (i, entry) in team.indexed) ...[
                        if (i > 0)
                          const Divider(height: 1, color: Color(0xFFF0ECF8)),
                        _TeamRow(
                          entry: entry,
                          isYou: entry.id == widget.member.uid,
                          canManage: _admin,
                          onToggle: (active) => _toggle(entry, active),
                          onRemove: () => _remove(entry),
                          onResend: () => _sendInvite(entry.email),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    required this.entry,
    required this.isYou,
    required this.canManage,
    required this.onToggle,
    required this.onRemove,
    required this.onResend,
  });

  final TeamEntry entry;
  final bool isYou;

  /// Admins get the switch, Send again and Remove; CSRs just see the list.
  final bool canManage;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRemove;
  final VoidCallback onResend;

  Widget _tag(String text, Color color) => Container(
    margin: const EdgeInsets.only(left: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    key: ValueKey('team-${entry.email}'),
    padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
    child: Row(
      children: [
        Avatar(CsrClient(uid: entry.email, name: entry.name)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    entry.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (entry.isAdmin) _tag('Admin', ClicksoneColors.purple),
                  if (entry.invited)
                    _tag('Not signed in yet', const Color(0xFFB7791F)),
                  if (isYou) _tag('You', const Color(0xFF37B980)),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                entry.email,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ClicksoneColors.mutedText,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        if (canManage && !isYou) ...[
          if (entry.invited)
            TextButton(
              key: ValueKey('team-resend-${entry.email}'),
              onPressed: onResend,
              child: const Text('Send again'),
            ),
          Tooltip(
            message: entry.active ? 'Access on' : 'Access off',
            child: Switch(
              key: ValueKey('team-switch-${entry.email}'),
              value: entry.active,
              onChanged: onToggle,
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline),
            color: ClicksoneColors.mutedText,
          ),
        ],
      ],
    ),
  );
}

class _Grow extends StatelessWidget {
  const _Grow({required this.wide, required this.flex, required this.child});

  final bool wide;
  final int flex;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      wide ? Expanded(flex: flex, child: child) : child;
}
