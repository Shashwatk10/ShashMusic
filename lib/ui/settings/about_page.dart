// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:shash_music/core/constants.dart';

/// About page showing app info, stats, and legal notices.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showDocDialog(
    BuildContext context, {
    required String title,
    required String assetPath,
  }) async {
    String text;
    try {
      text = await rootBundle.loadString(assetPath);
    } catch (e) {
      text = 'Unable to load $assetPath: $e';
    }
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 640,
          height: 460,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(height: 1.45),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            children: [
              // Accent banner card with app logo
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/branding/logo.png',
                        width: 56,
                        height: 56,
                      ),
                    ),
                    const SizedBox(width: 18),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.appName,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: colorScheme.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'v${AppConstants.version}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onPrimary.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              ListTile(
                leading: const Icon(Icons.code),
                title: const Text('GitHub'),
                subtitle: const Text(AppConstants.repoUrl),
                trailing: IconButton(
                  icon: const Icon(Icons.copy, size: 18),
                  tooltip: 'Copy link',
                  onPressed: () {
                    Clipboard.setData(
                        const ClipboardData(text: AppConstants.repoUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied GitHub URL')),
                    );
                  },
                ),
                onTap: () => _openUrl(context, AppConstants.repoUrl),
              ),
              ListTile(
                leading: const Icon(Icons.gavel_outlined),
                title: const Text('License (GPL-3.0-only)'),
                onTap: () => _showDocDialog(
                  context,
                  title: 'GNU General Public License v3.0',
                  assetPath: 'LICENSE',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms of Use'),
                onTap: () => _showDocDialog(
                  context,
                  title: 'Terms of Use',
                  assetPath: 'TERMS.md',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Privacy Policy'),
                onTap: () => _showDocDialog(
                  context,
                  title: 'Privacy Policy',
                  assetPath: 'PRIVACY.md',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.library_books_outlined),
                title: const Text('Third-party licenses'),
                onTap: () => _showDocDialog(
                  context,
                  title: 'Third-party licenses',
                  assetPath: 'THIRD_PARTY_LICENSES',
                ),
              ),

              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Developer',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const ListTile(
                leading: Icon(Icons.person_outline),
                title: Text('Made by ${AppConstants.author}'),
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new),
                title: const Text('Follow on GitHub'),
                subtitle: const Text(AppConstants.githubUrl),
                onTap: () => _openUrl(context, AppConstants.githubUrl),
              ),
              ListTile(
                leading: const Icon(Icons.work_outline),
                title: const Text('LinkedIn'),
                subtitle: const Text(AppConstants.linkedinUrl),
                onTap: () => _openUrl(context, AppConstants.linkedinUrl),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
