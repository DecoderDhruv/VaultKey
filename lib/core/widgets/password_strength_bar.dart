import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/core/password_strength_service.dart';

class PasswordStrengthBar extends StatelessWidget {
  const PasswordStrengthBar({super.key, required this.strength});

  final PasswordStrength strength;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = switch (strength.score) {
      0 => colorScheme.error,
      1 => colorScheme.tertiary,
      2 => colorScheme.primary,
      _ => const Color(0xFF16A36A),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: (strength.score + 1) / 4,
                  color: color,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              strength.label,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Estimated entropy: ${strength.entropyBits.round()} bits',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
