import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Privacy Policy',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18)),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('"Robina Matrimonial" App',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('Complete User Agreement',
                      style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _buildIntro(),
            _buildSection('1. Eligibility Criteria', [
              '1.1 The user must be of legal marriage age (18 years) according to Pakistani law.',
              '1.2 The user\'s purpose must be solely to search for marriage partners through Islamic Nikah.',
              '1.3 The user is bound to provide all personal information accurately and truthfully.',
            ]),
            _buildSection('2. User Duties and Responsibilities', [
              '2.1 Information Accuracy\n\nYou will provide complete truth about your identity, age, profession, financial status, and family background.\nYour account will be immediately suspended if any false information is provided.',
              '2.2 Ethical Behavior\n\nYou will use decent and ethical language with other users at all times.\nLegal action may be taken in cases of abuse, personal defamation, or harassment.',
              '2.3 Privacy Respect\n\nYou cannot share other users\' personal information without their permission.\nAll conversations will be protected under privacy laws.',
            ]),
            _buildSection('3. Payment Terms', [
              '3.1 Premium Service\n\n• Basic service is free\n• Payment is required for premium features\n• This fee is non-refundable',
              '3.2 Payment Method\n\n• All payments will be processed through secure platforms\n• Premium features will be activated after payment completion\n• The fee will not be refunded after payment',
            ]),
            _buildSection('4. Data Privacy and Protection', [
              '4.1 Data Protection\n\n• Your data will be protected under Pakistan\'s Prevention of Electronic Crimes Act 2016\n• Personal information will not be shared with third parties',
              '4.2 Data Sharing Circumstances\n\nWe may share your information only in the following circumstances:\n• When required by Pakistani law\n• When there is threat to someone\'s life or property',
            ]),
            _buildSection('5. Limitation of Liability', [
              '5.1 Platform Status\n\n• "Robina Matrimonial" only provides a platform\n• We do not guarantee any user\'s behavior, truthfulness, or intentions',
              '5.2 User Responsibility\n\n• Users should evaluate relationships using their own judgment and family consultation\n• We are not responsible for any financial or emotional damages',
            ]),
            _buildSection('6. Account Suspension and Termination', [
              '6.1 Suspension Reasons\n\nAccount will be immediately suspended in following cases:\n• Providing false information\n• Harassing other users\n• Involvement in unethical activities',
              '6.2 Agreement Termination\n\n• User can delete account at any time\n• Administration can suspend account for terms violation',
            ]),
            _buildSection('7. Applicable Law', [
              '7.1 Legal Jurisdiction\n\n• This agreement is governed by Pakistani laws\n• Any disputes will be resolved in Pakistani courts',
              '7.2 Islamic Teachings\n\n• All matters will be resolved according to Islamic teachings\n• Compliance with Islamic Shariah principles is mandatory',
            ]),
            _buildSection('8. Terms Modification', [
              '• We can modify these terms at any time\n• Modified terms will be updated in the app\n• Continued use will be considered as acceptance',
            ]),

            // Final confirmation box
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8, bottom: 20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('9. Final Confirmation',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary)),
                  SizedBox(height: 8),
                  Text(
                    '"I certify that I have read this agreement and agree to all its terms. I also acknowledge that I will abide by Pakistani laws and Islamic principles."',
                    style: TextStyle(
                        fontSize: 13,
                        color: AppColors.primary,
                        fontStyle: FontStyle.italic,
                        height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntro() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: const Text(
        'This agreement is established between the "Robina Matrimonial" application and its users. By using the app, you acknowledge and accept all terms and conditions of this agreement.',
        style: TextStyle(fontSize: 13, color: Colors.black87, height: 1.6),
      ),
    );
  }

  Widget _buildSection(String title, List<String> points) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 10),
          ...points.map((p) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Text(p,
                style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black87,
                    height: 1.6)),
          )),
        ],
      ),
    );
  }
}