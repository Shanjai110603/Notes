import 'package:flutter/material.dart';

/// Privacy manifesto and architecture transparency statement.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Security')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_user_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Zero-Knowledge & Offline',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Your thoughts, personal notes, and data belong strictly to you. Project Notes was engineered from day one to operate completely without cloud servers, user accounts, or external tracking.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer.withAlpha(220),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildItem(
            icon: Icons.wifi_off_rounded,
            title: 'No Internet Permission',
            description:
                'The app does not request or require Android internet permissions. It cannot communicate with remote servers.',
          ),
          _buildItem(
            icon: Icons.person_off_outlined,
            title: 'No User Accounts or Registration',
            description:
                'No email, username, phone number, or password is requested. Open the app and start writing immediately.',
          ),
          _buildItem(
            icon: Icons.block_flipped,
            title: 'No Tracking, Analytics, or Ads',
            description:
                'Zero third-party trackers, crash telemetry, advertising SDKs, or behavioral trackers are included in the codebase.',
          ),
          _buildItem(
            icon: Icons.lock_outline_rounded,
            title: 'Protected Vault Cryptography',
            description:
                'Vault notes are encrypted using AES-256 authenticated encryption with PBKDF2 key derivation. The app cannot recover your passphrase if forgotten.',
          ),
          _buildItem(
            icon: Icons.folder_shared_outlined,
            title: 'Full Data Ownership & Portability',
            description:
                'You can export your notes at any time to standard open Markdown (.md) or JSON archives with attachment preservation.',
          ),
        ],
      ),
    );
  }

  Widget _buildItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
