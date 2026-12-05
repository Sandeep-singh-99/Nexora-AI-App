import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/app/theme/app_theme.dart';
import 'package:nexora_ai_app/presentation/widgets/app_button.dart';
import 'package:nexora_ai_app/presentation/widgets/app_text_field.dart';
import 'package:nexora_ai_app/presentation/widgets/glass_container.dart';

void main() {
  group('AppTheme & AppColors Tests', () {
    test('light and dark themes have distinct backgrounds and readable controls', () {
      expect(AppTheme.darkTheme.scaffoldBackgroundColor, const Color(0xFF1C1E23));
      expect(AppTheme.darkTheme.brightness, Brightness.dark);
      expect(AppTheme.lightTheme.scaffoldBackgroundColor, const Color(0xFFF7F8FA));
      expect(AppTheme.lightTheme.brightness, Brightness.light);
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        final colors = theme.extension<AppColors>()!;
        final button = theme.filledButtonTheme.style!;
        expect(theme.brightness, colors.brightness);
        expect(theme.scaffoldBackgroundColor, colors.background);
        expect(theme.colorScheme.onSurface, colors.textPrimary);
        expect(button.backgroundColor!.resolve({}), colors.button);
        expect(button.foregroundColor!.resolve({}), colors.textPrimary);
        expect(button.side!.resolve({WidgetState.focused})!.color, colors.info);
        expect(theme.colorScheme.secondaryContainer, colors.accentSurface);
        for (final (text, background) in [
          (colors.textPrimary, colors.background),
          (colors.textMuted, colors.cardHover),
          (colors.textPrimary, colors.button),
          (colors.primary, colors.onPrimary),
          (colors.onUserBubble, colors.userBubble),
          (colors.textPrimary, colors.dangerFill),
          (colors.textPrimary, colors.successFill),
          (colors.info, colors.accentSurface),
          (colors.info, colors.userBubble),
        ]) {
          final textLuminance = text.computeLuminance() + 0.05;
          final surfaceLuminance = background.computeLuminance() + 0.05;
          final ratio = textLuminance / surfaceLuminance;
          expect(ratio >= 1 ? ratio : 1 / ratio, greaterThanOrEqualTo(4.5));
        }
      }
      expect(AppColors.light.card.computeLuminance(),
          greaterThan(AppColors.dark.card.computeLuminance()));
    });

    testWidgets('Widgets adapt colors dynamically in Light Theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final c = context.colors;
                expect(c, AppColors.light);
                return Column(
                  children: [
                    GlassContainer(
                      child: Text('Card', style: TextStyle(color: c.textPrimary)),
                    ),
                    AppButton(text: 'Primary Button', onPressed: () {}),
                    const AppTextField(labelText: 'Email', hintText: 'Enter email'),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Card'), findsOneWidget);
      expect(find.text('Primary Button'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
    });

    testWidgets('Widgets adapt colors dynamically in Dark Theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final c = context.colors;
                expect(c.brightness, Brightness.dark);
                return Column(
                  children: [
                    GlassContainer(
                      child: Text('Card', style: TextStyle(color: c.textPrimary)),
                    ),
                    AppButton(text: 'Dark Primary', onPressed: () {}),
                    const AppTextField(labelText: 'Username', hintText: 'Enter username'),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Card'), findsOneWidget);
      expect(find.text('Dark Primary'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
    });
  });
}
