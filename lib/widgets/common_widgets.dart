import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_theme.dart';
import '../utils/app_constants.dart';

// ─── PRIMARY BUTTON ───────────────────────────────────────────────────────────
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool fullWidth;
  final double? width;
  final IconData? icon;

  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.fullWidth = true,
    this.width,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: fullWidth ? double.infinity : width,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: onPressed == null && !isLoading
              ? AppColors.grey300
              : AppColors.primary,
          foregroundColor: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: isLoading
            ? const SizedBox(
          width: 22, height: 22,
          child: CircularProgressIndicator(
              color: AppColors.white, strokeWidth: 2.5),
        )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Text(text, style: AppTextStyles.button),
          ],
        ),
      ),
    );
  }
}

// ─── SECONDARY BUTTON ─────────────────────────────────────────────────────────
class SecondaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool fullWidth;
  final double? width;
  final IconData? icon;

  const SecondaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.fullWidth = true,
    this.width,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: fullWidth ? double.infinity : width,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Text(
              text,
              style: const TextStyle(
                fontFamily: 'Inter', fontSize: 16,
                fontWeight: FontWeight.w600, color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── CUSTOM TEXT FIELD ────────────────────────────────────────────────────────
class CustomTextField extends StatefulWidget {
  final String label;
  final String hint;
  final TextEditingController? controller;
  final bool isPassword;
  final TextInputType keyboardType;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final bool enabled;
  final int maxLines;
  final String? Function(String?)? validator;

  const CustomTextField({
    super.key,
    required this.label,
    required this.hint,
    this.controller,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.errorText,
    this.onChanged,
    this.suffixIcon,
    this.prefixIcon,
    this.enabled = true,
    this.maxLines = 1,
    this.validator,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: AppTextStyles.label),
        const SizedBox(height: 6),
        TextFormField(
          controller: widget.controller,
          obscureText: widget.isPassword ? _obscureText : false,
          keyboardType: widget.keyboardType,
          onChanged: widget.onChanged,
          enabled: widget.enabled,
          maxLines: widget.isPassword ? 1 : widget.maxLines,
          validator: widget.validator,
          style: AppTextStyles.body.copyWith(color: AppColors.black),
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: widget.prefixIcon,
            suffixIcon: widget.isPassword
                ? IconButton(
              icon: Icon(
                _obscureText
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.grey500, size: 20,
              ),
              onPressed: () =>
                  setState(() => _obscureText = !_obscureText),
            )
                : widget.suffixIcon,
            errorText: widget.errorText,
          ),
        ),
      ],
    );
  }
}

// ─── CUSTOM APP BAR ───────────────────────────────────────────────────────────
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBackButton;
  final List<Widget>? actions;
  final Widget? leading;
  final VoidCallback? onBack;

  const CustomAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
    this.actions,
    this.leading,
    this.onBack,
  });

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.primary,
      elevation: 0,
      centerTitle: true,
      leading: showBackButton
          ? IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            color: AppColors.white, size: 20),
        onPressed: onBack ?? () => Navigator.of(context).pop(),
      )
          : leading,
      title: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Inter', fontSize: 18,
          fontWeight: FontWeight.w600, color: AppColors.white,
        ),
      ),
      actions: actions,
    );
  }
}

// ─── BOTTOM SHEET PICKER ──────────────────────────────────────────────────────
class BottomSheetPicker extends StatefulWidget {
  final String title;
  final List<String> options;
  final String? selectedValue;
  final bool multiSelect;
  final List<String>? selectedValues;
  final bool searchable;

  const BottomSheetPicker({
    super.key,
    required this.title,
    required this.options,
    this.selectedValue,
    this.multiSelect = false,
    this.selectedValues,
    this.searchable = false,
  });

  static Future<dynamic> show(
      BuildContext context, {
        required String title,
        required List<String> options,
        String? selectedValue,
        bool multiSelect = false,
        List<String>? selectedValues,
        bool searchable = false,
      }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BottomSheetPicker(
        title: title,
        options: options,
        selectedValue: selectedValue,
        multiSelect: multiSelect,
        selectedValues: selectedValues,
        searchable: searchable,
      ),
    );
  }

  @override
  State<BottomSheetPicker> createState() => _BottomSheetPickerState();
}

class _BottomSheetPickerState extends State<BottomSheetPicker> {
  late List<String> _filtered;
  late List<String> _selected;
  String? _singleSelected;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filtered = widget.options;
    _selected = List.from(widget.selectedValues ?? []);
    _singleSelected = widget.selectedValue;
  }

  void _onSearch(String query) {
    setState(() {
      _filtered = widget.options
          .where((o) => o.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (_, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 14),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  children: [
                    Text(widget.title,
                        style: const TextStyle(
                          fontFamily: 'Inter', fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.white,
                        )),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Icons.close,
                          color: AppColors.white, size: 22),
                    ),
                  ],
                ),
              ),
              if (widget.searchable)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearch,
                    decoration: const InputDecoration(
                      hintText: 'Search...',
                      prefixIcon: Icon(Icons.search,
                          color: AppColors.grey500),
                      contentPadding:
                      EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: _filtered.length,
                  itemBuilder: (_, i) {
                    final option = _filtered[i];
                    final isSelected = widget.multiSelect
                        ? _selected.contains(option)
                        : _singleSelected == option;
                    return ListTile(
                      title: Text(option, style: AppTextStyles.body),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary, size: 22)
                          : null,
                      tileColor: isSelected
                          ? AppColors.primaryLight
                          : null,
                      onTap: () {
                        if (widget.multiSelect) {
                          setState(() {
                            if (_selected.contains(option)) {
                              _selected.remove(option);
                            } else {
                              _selected.add(option);
                            }
                          });
                        } else {
                          Navigator.pop(context, option);
                        }
                      },
                    );
                  },
                ),
              ),
              if (widget.multiSelect)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: PrimaryButton(
                    text: 'Done (${_selected.length} selected)',
                    onPressed: () =>
                        Navigator.pop(context, _selected),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ─── SNACKBAR ─────────────────────────────────────────────────────────────────
void showAppSnackBar(BuildContext context, String message,
    {bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message,
          style: const TextStyle(
            fontFamily: 'Inter', fontSize: 14,
            color: AppColors.white,
          )),
      backgroundColor:
      isError ? AppColors.error : AppColors.primary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.all(16),
    ),
  );
}

// ─── CONFIRM DIALOG ───────────────────────────────────────────────────────────
class ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback onConfirm;
  final bool isDanger;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmText,
    required this.cancelText,
    required this.onConfirm,
    this.isDanger = false,
  });

  static Future<bool?> show(
      BuildContext context, {
        required String title,
        required String message,
        required String confirmText,
        String cancelText = 'Cancel',
        bool isDanger = false,
      }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        isDanger: isDanger,
        onConfirm: () => Navigator.pop(context, true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.primary, width: 1)),
      title: Text(title, style: AppTextStyles.h3.copyWith(color: AppColors.primary)),
      content: Text(message, style: AppTextStyles.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelText, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: isDanger ? AppColors.error : AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onConfirm,
          child: Text(confirmText),
        ),
      ],
    );
  }
}

// ─── STEP PROGRESS ────────────────────────────────────────────────────────────
class StepProgress extends StatelessWidget {
  final int current;
  final int total;

  const StepProgress(
      {super.key, required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44, height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: 2),
      ),
      child: Center(
        child: Text(
          '$current/$total',
          style: const TextStyle(
            fontFamily: 'Inter', fontSize: 13,
            fontWeight: FontWeight.w700, color: AppColors.white,
          ),
        ),
      ),
    );
  }
}

// ─── EMPTY STATE ──────────────────────────────────────────────────────────────
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? buttonText;
  final VoidCallback? onButton;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.buttonText,
    this.onButton,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80, height: 80,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryLight,
              ),
              child: Icon(icon, size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: AppTextStyles.h3,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(subtitle,
                style: AppTextStyles.body
                    .copyWith(color: AppColors.grey600),
                textAlign: TextAlign.center),
            if (buttonText != null) ...[
              const SizedBox(height: 24),
              PrimaryButton(
                  text: buttonText!, onPressed: onButton),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── LOADING OVERLAY ─────────────────────────────────────────────────────────
class LoadingOverlay extends StatelessWidget {
  final Widget child;
  final bool isLoading;

  const LoadingOverlay(
      {super.key, required this.child, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          const ColoredBox(
            color: Color(0x80000000),
            child: Center(
              child: CircularProgressIndicator(
                  color: AppColors.primary),
            ),
          ),
      ],
    );
  }
}

// ─── APP NETWORK IMAGE ───────────────────────────────────────────────────────
class AppNetworkImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveContainer = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.grey200,
        borderRadius: borderRadius ?? BorderRadius.zero,
      ),
      clipBehavior: borderRadius != null ? Clip.antiAlias : Clip.none,
      child: (url == null || url!.isEmpty)
          ? (errorWidget ?? _buildError())
          : CachedNetworkImage(
              imageUrl: url!,
              fit: fit,
              width: width,
              height: height,
              placeholder: (context, url) => placeholder ?? _buildShimmer(),
              errorWidget: (context, url, error) => errorWidget ?? _buildError(),
            ),
    );

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: effectiveContainer,
      );
    }
    return effectiveContainer;
  }

  Widget _buildShimmer() {
    return Shimmer.fromColors(
      baseColor: AppColors.grey200,
      highlightColor: AppColors.white,
      child: Container(
        width: width ?? double.infinity,
        height: height ?? double.infinity,
        color: AppColors.grey200,
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: AppColors.grey500,
        size: (width != null && width! < 50) ? 16 : 24,
      ),
    );
  }
}

// ─── USER AVATAR ─────────────────────────────────────────────────────────────
/// Replacement for CircleAvatar + CachedNetworkImageProvider.
/// Handles 404 / null / empty photo URLs gracefully — no exceptions in console.
class UserAvatar extends StatelessWidget {
  final String? photoUrl;
  final double radius;
  final Color? backgroundColor;
  final double iconSize;
  final Color iconColor;
  final bool showOnline;

  const UserAvatar({
    super.key,
    this.photoUrl,
    this.radius = 24,
    this.backgroundColor,
    this.iconSize = 24,
    this.iconColor = AppColors.primary,
    this.showOnline = false,
  });

  String _resolveUrl(String url) {
    if (url.startsWith('http')) return url;
    return '${AppConstants.baseUrl}/$url';
  }

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.primaryLight;
    final diameter = radius * 2;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;

    final avatar = ClipOval(
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: hasPhoto
            ? CachedNetworkImage(
                imageUrl: _resolveUrl(photoUrl!),
                fit: BoxFit.cover,
                width: diameter,
                height: diameter,
                // ✅ Silent placeholder — no shimmer shake on small avatars
                placeholder: (_, __) => Container(
                  color: bg,
                  child: Icon(Icons.person, color: iconColor, size: iconSize),
                ),
                // ✅ 404 or any error → graceful fallback icon, no crash
                errorWidget: (_, __, ___) => Container(
                  color: bg,
                  child: Icon(Icons.person, color: iconColor, size: iconSize),
                ),
              )
            : Container(
                color: bg,
                child: Icon(Icons.person, color: iconColor, size: iconSize),
              ),
      ),
    );

    if (!showOnline) return avatar;

    return Stack(
      children: [
        avatar,
        Positioned(
          bottom: 0, right: 0,
          child: Container(
            width: radius * 0.55,
            height: radius * 0.55,
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── BLUE TICK ────────────────────────────────────────────────────────────────
class BlueTick extends StatelessWidget {
  final double size;
  const BlueTick({super.key, this.size = 16});

  static bool shouldShow(Map<String, dynamic>? data, String key) {
    if (data == null) return false;
    return (data[key] ?? 'none').toString().toLowerCase() == 'verified';
  }

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.verified, color: Colors.blue, size: size);
  }
}