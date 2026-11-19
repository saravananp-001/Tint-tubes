import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/app_background.dart';

/// Where players write to ask about their data or have it deleted.
const kPrivacyContact = 'saravananpmech001@gmail.com';

/// The privacy policy as (heading, text) pairs. Keep it in step with
/// `docs/privacy-policy.md`, which is the copy linked from the store.
const kPrivacyPolicy = <(String, String)>[
  (
    'What the game saves online',
    'If you tell us you are 13 or older, the game saves your nickname, '
        'your age range and your score (stars, levels, weekly stars and '
        'daily puzzle moves) to our server, under a random player ID. '
        'Your profile picture may be saved there too. We do not ask for '
        'your real name, email address, phone number or location.',
  ),
  (
    'Players under 13',
    'If you choose the under-13 age range, nothing about you is sent to '
        'our server. Your profile and progress stay on your device.',
  ),
  (
    'What other players can see',
    'Only if you switch on "Join the online leaderboard": your nickname, '
        'score and player level. Nobody else ever sees your age range or '
        'your picture.',
  ),
  (
    'What we do not do',
    'The game has no adverts and no tracking. We do not sell or share '
        'your data. It is stored with Google Firebase, which keeps it on '
        'our behalf.',
  ),
  (
    'Reminders',
    'The daily reminder is created on your device and is off unless you '
        'switch it on. Nothing is sent to us for it.',
  ),
  (
    'Deleting your data',
    'Write to $kPrivacyContact with your player ID, shown below, and we '
        'will delete your online profile and scores within 30 days. '
        'Uninstalling the game removes everything stored on your device.',
  ),
];

/// The privacy policy and the player's ID for deletion requests.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, required this.playerId});

  /// The player's online ID, or null if nothing was uploaded.
  final String? playerId;

  @override
  Widget build(BuildContext context) {
    final id = playerId;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Privacy'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: AppBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              for (final (heading, text) in kPrivacyPolicy) ...[
                Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  text,
                  style: const TextStyle(color: Colors.white70, height: 1.4),
                ),
                const SizedBox(height: 18),
              ],
              Card(
                color: const Color(0x22FFFFFF),
                elevation: 0,
                child: ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Your player ID'),
                  subtitle: Text(id ?? 'None. Nothing is saved online.'),
                  trailing: id == null
                      ? null
                      : IconButton(
                          tooltip: 'Copy',
                          icon: const Icon(Icons.copy_rounded),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: id));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Player ID copied.'),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
