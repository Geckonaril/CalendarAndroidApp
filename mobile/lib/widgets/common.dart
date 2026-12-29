import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';

/// Klavyeyi kapatır ve alanın odağını bırakır; açılan sayfa veya
/// pencere kapanınca klavye kendiliğinden geri gelmez.
void hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Ekranın altında kısa bir bilgi mesajı gösterir.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// [action] sırasında oluşan API hatasını mesaj olarak gösterir.
/// İşlem başarılıysa true döner.
Future<bool> runWithErrorMessage(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);

  try {
    await action();
    return true;
  } on SessionExpiredException {
    // Kullanıcı zaten giriş ekranına yönlendirilir.
    return false;
  } on ApiException catch (error) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error.message)));
    return false;
  }
}

/// Kalıcı bir işlemden önce onay ister.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: destructive ? destructiveStyle(context) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );

  return confirmed ?? false;
}

/// Silme gibi geri alınamayan işlemlerin düğmesi.
ButtonStyle destructiveStyle(BuildContext context) => FilledButton.styleFrom(
  backgroundColor: context.scheme.error,
  foregroundColor: context.scheme.onError,
);

/// Küçük renk noktası.
class ColorDot extends StatelessWidget {
  final String? hex;
  final double size;

  const ColorDot(this.hex, {super.key, this.size = 12});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: context.toneOf(hex).accent,
      shape: BoxShape.circle,
    ),
  );
}

/// Kart içindeki grupların üstündeki küçük başlık.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const SectionLabel(
    this.text, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 8),
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: context.text.labelMedium?.copyWith(
              color: context.colors.muted,
              fontSize: 13,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Satırları ince çizgilerle ayıran, yuvarlak köşeli kart.
class GroupCard extends StatelessWidget {
  final List<Widget> children;

  /// Ayırıcı çizginin soldan boşluğu (simge genişliği kadar).
  final double dividerIndent;

  const GroupCard({super.key, required this.children, this.dividerIndent = 56});

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) Divider(indent: dividerIndent),
          child,
        ],
      ],
    ),
  );
}

/// Liste boşken gösterilen simge ve açıklama.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 34, color: context.colors.faint),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: context.text.titleSmall?.copyWith(color: context.colors.muted),
        ),
        if (message != null) ...[
          const SizedBox(height: 4),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.muted,
              height: 1.4,
            ),
          ),
        ],
        if (action != null) ...[const SizedBox(height: 10), action!],
      ],
    ),
  );
}

/// Liste yüklenemediğinde neden ve yeniden deneme düğmesi.
class LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const LoadError({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_rounded,
    title: message,
    action: TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
  );
}

/// Paletten renk seçtiren ızgara.
class ColorPicker extends StatelessWidget {
  final String? selectedHex;
  final ValueChanged<String> onSelected;

  const ColorPicker({
    super.key,
    required this.selectedHex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 8,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final option in colorOptions)
          ColorSwatchButton(
            name: option.name,
            hex: option.hex,
            selected: option.hex.toUpperCase() == selectedHex?.toUpperCase(),
            onTap: () => onSelected(option.hex),
          ),
      ],
    );
  }
}

class ColorSwatchButton extends StatelessWidget {
  final String name;
  final String hex;
  final bool selected;
  final VoidCallback onTap;

  const ColorSwatchButton({
    super.key,
    required this.name,
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(hex);

    return Semantics(
      label: name,
      button: true,
      selected: selected,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 32,
              height: 32,
              padding: EdgeInsets.all(selected ? 3 : 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? tone.accent : Colors.transparent,
                  width: 2,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tone.accent,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? Icon(Icons.check_rounded, size: 16, color: tone.onAccent)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kaydederken içinde ilerleme göstergesi çıkan birincil düğme.
class SubmitButton extends StatelessWidget {
  final String label;
  final bool isBusy;
  final bool isDestructive;
  final VoidCallback? onPressed;

  const SubmitButton({
    super.key,
    required this.label,
    required this.isBusy,
    this.isDestructive = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => FilledButton(
    style: isDestructive ? destructiveStyle(context) : null,
    onPressed: isBusy ? null : onPressed,
    child: isBusy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          )
        : Text(label),
  );
}
