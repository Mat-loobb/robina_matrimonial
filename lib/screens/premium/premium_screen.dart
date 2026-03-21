import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/api_client.dart';
import '../../utils/api_constants.dart';
import 'dart:async';

// ── Product IDs — Google Play se match karo
const String _monthly = 'premium_monthly';
const String _sixMonth = 'premium_6month';
const String _yearly = 'premium_yearly';
const Set<String> _productIds = {_monthly, _sixMonth, _yearly};

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  int _selected = 1;
  List<Map<String, dynamic>> _plans = [];
  bool _isLoading = true;
  bool _isSubscribing = false;
  Map<String, dynamic>? _currentSubscription;

  // In-App Purchase
  final InAppPurchase _iap = InAppPurchase.instance;
  List<ProductDetails> _products = [];
  late StreamSubscription<List<PurchaseDetails>> _purchaseSub;
  bool _iapAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    _initIAP();
  }

  @override
  void dispose() {
    _purchaseSub.cancel();
    super.dispose();
  }

  Future<void> _initIAP() async {
    final available = await _iap.isAvailable();
    if (!available) {
      setState(() => _iapAvailable = false);
      return;
    }
    setState(() => _iapAvailable = true);

    // Purchase stream listen karo
    _purchaseSub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _purchaseSub.cancel(),
      onError: (e) => debugPrint('IAP Error: $e'),
    );

    // Products load karo
    final response = await _iap.queryProductDetails(_productIds);
    if (mounted) {
      setState(() => _products = response.productDetails);
    }
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        // Backend pe verify karo
        await _verifyAndActivate(purchase);
        await _iap.completePurchase(purchase);
      } else if (purchase.status == PurchaseStatus.error) {
        if (mounted) {
          setState(() => _isSubscribing = false);
          showAppSnackBar(context, 'Purchase failed. Try again.', isError: true);
        }
      } else if (purchase.status == PurchaseStatus.canceled) {
        if (mounted) setState(() => _isSubscribing = false);
      }
    }
  }

  Future<void> _verifyAndActivate(PurchaseDetails purchase) async {
    try {
      final response = await ApiClient.post(
        '/premium/verify-google-play',
        data: {
          'product_id': purchase.productID,
          'purchase_token': purchase.verificationData.serverVerificationData,
        },
      );

      if (mounted) {
        setState(() => _isSubscribing = false);
        if (response.data['success'] == true) {
          _showSuccessDialog(purchase.productID);
          _loadData();
        } else {
          showAppSnackBar(context, 'Verification failed', isError: true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubscribing = false);
        showAppSnackBar(context, 'Activation failed. Contact support.', isError: true);
      }
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final plansResult = await ApiClient.get(ApiConstants.premiumPlans);
      final subResult = await ApiClient.get(ApiConstants.mySubscription);
      if (mounted) {
        setState(() {
          _plans = List<Map<String, dynamic>>.from(plansResult.data ?? []);
          if (subResult.data['is_premium'] == true) {
            _currentSubscription = subResult.data['subscription'];
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Plan index se product ID nikalo
  String _getProductId(int index) {
    if (index == 0) return _monthly;
    if (index == 1) return _sixMonth;
    return _yearly;
  }

  // ── Subscribe button
  Future<void> _startPurchase() async {
    if (!_iapAvailable) {
      showAppSnackBar(context, 'Google Play not available', isError: true);
      return;
    }

    final productId = _getProductId(_selected);
    final product = _products.where((p) => p.id == productId).firstOrNull;

    if (product == null) {
      showAppSnackBar(context, 'Product not found. Try again.', isError: true);
      return;
    }

    setState(() => _isSubscribing = true);

    final param = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: param);
  }

  // ── Restore purchases
  Future<void> _restorePurchases() async {
    showAppSnackBar(context, 'Restoring purchases...');
    await _iap.restorePurchases();
  }

  void _showSuccessDialog(String productId) {
    String planName = 'Premium';
    if (productId == _monthly) planName = '1 Month Premium';
    if (productId == _sixMonth) planName = '6 Months Premium';
    if (productId == _yearly) planName = '1 Year Premium';

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64, height: 64,
              decoration: const BoxDecoration(
                shape: BoxShape.circle, color: AppColors.primaryLight,
              ),
              child: const Icon(Icons.check_rounded, color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 14),
            const Text('Payment Successful!', style: TextStyle(
              fontFamily: 'Inter', fontSize: 16,
              fontWeight: FontWeight.w700, color: AppColors.black,
            ), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text('Welcome to $planName!\nYour subscription is now active.',
                style: const TextStyle(
                  fontFamily: 'Inter', fontSize: 13,
                  color: AppColors.grey600, height: 1.5,
                ), textAlign: TextAlign.center),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity, height: 44,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary, elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Start Exploring', style: TextStyle(
                  fontFamily: 'Inter', fontSize: 14,
                  fontWeight: FontWeight.w600, color: AppColors.white,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const List<_Feature> _features = [
    _Feature(icon: Icons.visibility_rounded, label: 'See Who Liked You'),
    _Feature(icon: Icons.chat_bubble_rounded, label: 'Unlimited Messages'),
    _Feature(icon: Icons.star_rounded, label: 'Priority Matches'),
    _Feature(icon: Icons.rocket_launch_rounded, label: 'Profile Boost'),
    _Feature(icon: Icons.done_all_rounded, label: 'Read Receipts'),
    _Feature(icon: Icons.block_rounded, label: 'No Ads'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(title: 'Go Premium'),
      body: _isLoading
          ? const Center(
          child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Active subscription banner
            if (_currentSubscription != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.primary, width: 1.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.workspace_premium_rounded,
                        color: AppColors.primary, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Active: ${_currentSubscription!['plan_name']}',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            'Expires: ${_currentSubscription!['expires_at']?.toString().substring(0, 10) ?? ''}',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              color: AppColors.grey600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46, height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFFD4AF37),
                        size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Unlock Full Access',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            )),
                        SizedBox(height: 2),
                        Text('Find your life partner faster',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: Colors.white70,
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Plans
            if (_plans.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No plans available',
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppColors.grey500)),
              )
            else
              ...List.generate(_plans.length, (i) {
                final p = _plans[i];
                final sel = _selected == i;
                final savings = p['savings_percent'] ?? 0;
                return GestureDetector(
                  onTap: () => setState(() => _selected = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: sel
                          ? AppColors.primaryLight
                          : AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: sel
                            ? AppColors.primary
                            : AppColors.grey200,
                        width: sel ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 20, height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: sel
                                ? AppColors.primary
                                : AppColors.white,
                            border: Border.all(
                              color: sel
                                  ? AppColors.primary
                                  : AppColors.grey400,
                              width: 1.5,
                            ),
                          ),
                          child: sel
                              ? const Icon(Icons.check,
                              color: AppColors.white, size: 12)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(p['name'] ?? '',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: sel
                                        ? AppColors.primary
                                        : AppColors.black,
                                  )),
                              Text(
                                  'PKR ${p['price_per_month']}/month',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    color: AppColors.grey500,
                                  )),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('PKR ${p['price_pkr']}',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: sel
                                      ? AppColors.primary
                                      : AppColors.black,
                                )),
                            if (savings > 0) ...[
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius:
                                  BorderRadius.circular(8),
                                ),
                                child: Text('Save $savings%',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.white,
                                    )),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 18),

            // Features
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.grey100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: _features
                    .map((f) => Padding(
                  padding:
                  const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 28, height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(f.icon,
                            color: AppColors.primary,
                            size: 14),
                      ),
                      const SizedBox(width: 12),
                      Text(f.label,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: AppColors.black,
                            fontWeight: FontWeight.w500,
                          )),
                    ],
                  ),
                ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 20),

            // Subscribe Button
            SizedBox(
              width: double.infinity, height: 46,
              child: ElevatedButton(
                onPressed: _isSubscribing ? null : _startPurchase,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor:
                  AppColors.primary.withOpacity(0.7),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: _isSubscribing
                    ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white),
                    ),
                    SizedBox(width: 10),
                    Text('Processing...',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.white,
                        )),
                  ],
                )
                    : const Text('Subscribe Now',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.white,
                    )),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _restorePurchases,
              child: const Text('Restore Purchase',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.primary,
                    decoration: TextDecoration.underline,
                  )),
            ),
            const SizedBox(height: 10),
            const Text(
              'Subscription auto-renews. Cancel anytime.',
              style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: AppColors.grey400),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _Feature {
  final IconData icon;
  final String label;
  const _Feature({required this.icon, required this.label});
}