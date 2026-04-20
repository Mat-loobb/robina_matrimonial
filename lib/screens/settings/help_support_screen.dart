import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  Future<void> _launchWhatsApp(BuildContext context) async {
    const number = '923411485114';
    const message = 'Hello, I need help with Robina Matrimonial app.';
    final url = 'https://wa.me/$number?text=${Uri.encodeComponent(message)}';
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(context, 'Could not open WhatsApp', isError: true);
      }
    }
  }

  Future<void> _launchEmail(BuildContext context) async {
    const email = 'info@robinamarriagebureau.com';
    const subject = 'Support Request - Robina Matrimonial';
    final url = 'mailto:$email?subject=${Uri.encodeComponent(subject)}';
    try {
      await launchUrl(Uri.parse(url));
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(context, 'Could not open email app', isError: true);
      }
    }
  }

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    showAppSnackBar(context, '$label copied!');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Help & Support',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18)),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.support_agent_rounded,
                        color: Colors.white, size: 44),
                    SizedBox(height: 10),
                    Text('We\'re Here to Help!',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 4),
                    Text('Contact us through any of the options below',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
              const SizedBox(height: 24),
        
              const Text('Contact Us',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87)),
              const SizedBox(height: 12),
        
              // WhatsApp Card
              _ContactCard(
                icon: Icons.chat_rounded,
                iconColor: const Color(0xFF25D366),
                iconBg: const Color(0xFFE8F5E9),
                title: 'WhatsApp',
                subtitle: '+92 341 1485114',
                onTap: () => _launchWhatsApp(context),
                onCopy: () =>
                    _copyToClipboard(context, '03411485114', 'WhatsApp number'),
              ),
              const SizedBox(height: 12),
        
              // Email Card
              _ContactCard(
                icon: Icons.email_rounded,
                iconColor: AppColors.primary,
                iconBg: AppColors.primaryLight,
                title: 'Email',
                subtitle: 'info@robinamarriagebureau.com',
                onTap: () => _launchEmail(context),
                onCopy: () => _copyToClipboard(
                    context, 'info@robinamarriagebureau.com', 'Email address'),
              ),
              const SizedBox(height: 28),
        
              // FAQs
              const Text('Frequently Asked Questions',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87)),
              const SizedBox(height: 12),
        
              _FaqTile(
                question: 'How do I upgrade to Premium?',
                answer:
                'Go to your Profile tab → tap "Upgrade to Premium" → choose a plan and complete payment.',
              ),
              _FaqTile(
                question: 'How do I verify my profile?',
                answer:
                'Go to Settings → Get Verified → submit your CNIC or other required documents for verification.',
              ),
              _FaqTile(
                question: 'How do I delete my account?',
                answer:
                'Go to Settings → Account → Delete Account. Note: this action is permanent.',
              ),
              _FaqTile(
                question: 'How do I block someone?',
                answer:
                'Open the chat with that user → tap the 3 dots (⋮) in the top right → tap Block User.',
              ),
              _FaqTile(
                question: 'My messages are not sending. What should I do?',
                answer:
                'Check your internet connection. If the issue persists, force close the app and reopen it. Contact support if the problem continues.',
              ),
        
              const SizedBox(height: 20),
        
              // Response time note
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(children: [
                  Icon(Icons.access_time_rounded,
                      color: Colors.amber.shade700, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'We typically respond within 24 hours on business days.',
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.amber.shade900,
                          height: 1.4),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor, iconBg;
  final String title, subtitle;
  final VoidCallback onTap, onCopy;

  const _ContactCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ),
            ),
            // Copy button
            IconButton(
              onPressed: onCopy,
              icon: Icon(Icons.copy_rounded, color: Colors.grey[400], size: 18),
              tooltip: 'Copy',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
          ]),
        ),
      ),
    );
  }
}

class _FaqTile extends StatefulWidget {
  final String question, answer;
  const _FaqTile({required this.question, required this.answer});

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: _expanded ? AppColors.primary : Colors.grey[200]!,
            width: _expanded ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(widget.question,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _expanded
                              ? AppColors.primary
                              : Colors.black87)),
                ),
                Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: _expanded ? AppColors.primary : Colors.grey[400],
                    size: 20),
              ]),
              if (_expanded) ...[
                const SizedBox(height: 8),
                Text(widget.answer,
                    style: const TextStyle(
                        fontSize: 13, color: Colors.black54, height: 1.5)),
              ]
            ],
          ),
        ),
      ),
    );
  }
}
