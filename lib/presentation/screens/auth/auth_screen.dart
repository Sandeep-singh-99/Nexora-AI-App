import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_event.dart';
import '../../blocs/auth/auth_state.dart';
import 'auth_brand_panel.dart';
import 'forgot_password_dialog.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen.login({super.key}) : isRegister = false;
  const AuthScreen.register({super.key}) : isRegister = true;

  final bool isRegister;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmation = true;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    final auth = context.read<AuthBloc>();
    if (auth.state is AuthLoading || !_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();
    HapticUtils.mediumImpact();
    setState(() => _error = null);

    final email = _email.text.trim();
    final password = _password.text;
    if (widget.isRegister) {
      auth.add(
        AuthRegisterRequested(
          email: email,
          username: _username.text.trim(),
          password: password,
        ),
      );
    } else {
      auth.add(AuthLoginRequested(email: email, password: password));
    }
  }

  Future<void> _showPasswordReset() async {
    final auth = context.read<AuthBloc>();
    HapticUtils.lightImpact();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: auth,
        child: const ForgotPasswordDialog(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final background =
        colors.isDark ? const Color(0xFF12191A) : const Color(0xFFF7F8F4);
    final accent =
        colors.isDark ? const Color(0xFFAAF1CF) : const Color(0xFF165D47);
    final onAccent = colors.isDark ? const Color(0xFF10241D) : Colors.white;
    final isRegister = widget.isRegister;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is Authenticated) {
              TextInput.finishAutofillContext();
              context.go('/chat');
            } else if (state is AuthFailureState &&
                ModalRoute.of(context)?.isCurrent == true) {
              setState(() => _error = state.message);
            }
          },
          builder: (context, state) {
            return LayoutBuilder(
              builder: (context, viewport) {
                final wide = viewport.maxWidth >= 880 &&
                    MediaQuery.sizeOf(context).height >= 420;
                final padding = viewport.maxWidth < 380 ? 20.0 : 32.0;
                final form = SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    padding,
                    wide ? 34 : 26,
                    padding,
                    32,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 400,
                        minHeight: wide && viewport.maxHeight > 66
                            ? viewport.maxHeight - 66
                            : 0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!wide) ...[
                            AuthBrandPanel(
                                isRegister: isRegister, compact: true),
                            const SizedBox(height: 28),
                          ],
                          Semantics(
                            header: true,
                            child: Text(
                              isRegister
                                  ? 'Create your account'
                                  : 'Welcome back',
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: wide ? 42 : 34,
                                height: 1.08,
                                letterSpacing: -1.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isRegister
                                ? 'Set up your Nexora AI workspace.'
                                : 'Sign in to your Nexora AI workspace.',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 26),
                          AutofillGroup(
                            onDisposeAction: AutofillContextAction.cancel,
                            child: _buildForm(
                              colors,
                              accent,
                              onAccent,
                              isLoading: state is AuthLoading,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Divider(color: colors.border),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              Text(
                                isRegister
                                    ? 'Already have an account?'
                                    : 'New to Nexora?',
                                style: TextStyle(color: colors.textSecondary),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: accent,
                                  minimumSize: const Size(48, 48),
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                ),
                                onPressed: state is AuthLoading
                                    ? null
                                    : () {
                                        HapticUtils.lightImpact();
                                        context.go(isRegister
                                            ? '/login'
                                            : '/register');
                                      },
                                child: Text(isRegister
                                    ? 'Sign in'
                                    : 'Create an account'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: AuthBrandPanel(isRegister: isRegister),
                        ),
                      ),
                      Expanded(child: form),
                    ],
                  );
                }

                return form;
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(
    AppColors colors,
    Color accent,
    Color onAccent, {
    required bool isLoading,
  }) {
    final isRegister = widget.isRegister;
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isRegister) ...[
            _field(
              colors: colors,
              accent: accent,
              controller: _username,
              label: 'Username',
              hint: 'Choose a username',
              icon: Icons.person_outline_rounded,
              autofill: AutofillHints.newUsername,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a username';
                }
                return value.trim().length < 3
                    ? 'Use at least 3 characters'
                    : null;
              },
            ),
            const SizedBox(height: 14),
          ],
          _field(
            colors: colors,
            accent: accent,
            controller: _email,
            label: 'Email address',
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
            autofill: isRegister ? AutofillHints.email : AutofillHints.username,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter your email address';
              }
              return value.contains('@') && value.contains('.')
                  ? null
                  : 'Enter a valid email address';
            },
          ),
          const SizedBox(height: 14),
          _field(
            colors: colors,
            accent: accent,
            controller: _password,
            label: 'Password',
            hint: isRegister ? 'At least 6 characters' : 'Enter your password',
            icon: Icons.lock_outline_rounded,
            autofill:
                isRegister ? AutofillHints.newPassword : AutofillHints.password,
            hide: _hidePassword,
            toggle: () => setState(() => _hidePassword = !_hidePassword),
            onSubmit: isRegister ? null : _submit,
            validator: (value) {
              if (value == null || value.isEmpty) return 'Enter your password';
              return value.length < 6 ? 'Use at least 6 characters' : null;
            },
          ),
          if (isRegister) ...[
            const SizedBox(height: 14),
            _field(
              colors: colors,
              accent: accent,
              controller: _confirmation,
              label: 'Confirm password',
              hint: 'Re-enter your password',
              icon: Icons.lock_outline_rounded,
              autofill: AutofillHints.newPassword,
              hide: _hideConfirmation,
              toggle: () =>
                  setState(() => _hideConfirmation = !_hideConfirmation),
              onSubmit: _submit,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Confirm your password';
                }
                return value != _password.text
                    ? 'Passwords do not match'
                    : null;
              },
            ),
            const SizedBox(height: 20),
          ] else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: isLoading ? null : _showPasswordReset,
                child: const Text('Forgot password?'),
              ),
            ),
          if (_error case final message?) ...[
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: colors.error),
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    Text(message, style: TextStyle(color: colors.textPrimary)),
              ),
            ),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: isLoading ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: onAccent,
              disabledBackgroundColor: colors.surface,
              disabledForegroundColor: colors.textSecondary,
              minimumSize: const Size(48, 54),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    isLoading
                        ? 'Please wait…'
                        : (isRegister ? 'Create account' : 'Sign in'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                if (isLoading)
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.textSecondary,
                    ),
                  )
                else
                  const Icon(Icons.arrow_forward_rounded, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required AppColors colors,
    required Color accent,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String autofill,
    required FormFieldValidator<String> validator,
    TextInputType? keyboardType,
    bool hide = false,
    VoidCallback? toggle,
    VoidCallback? onSubmit,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final isPassword = toggle != null;
    return TextFormField(
      controller: controller,
      keyboardType:
          keyboardType ?? (isPassword ? TextInputType.visiblePassword : null),
      autofillHints: [autofill],
      obscureText: hide,
      autocorrect: false,
      enableSuggestions:
          !isPassword && keyboardType != TextInputType.emailAddress,
      textInputAction:
          onSubmit == null ? TextInputAction.next : TextInputAction.done,
      onFieldSubmitted: onSubmit == null ? null : (_) => onSubmit(),
      validator: validator,
      style: TextStyle(fontSize: 15, color: colors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle:
            TextStyle(color: colors.textSecondary, fontWeight: FontWeight.w600),
        floatingLabelStyle:
            TextStyle(color: colors.textSecondary, fontWeight: FontWeight.w600),
        hintText: hint,
        hintStyle: TextStyle(color: colors.textSecondary, fontSize: 14),
        prefixIcon: Icon(icon, size: 19, color: colors.textSecondary),
        suffixIcon: toggle == null
            ? null
            : IconButton(
                tooltip: hide
                    ? 'Show ${label.toLowerCase()}'
                    : 'Hide ${label.toLowerCase()}',
                onPressed: () {
                  HapticUtils.selectionClick();
                  toggle();
                },
                icon: Icon(
                  hide
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: colors.textSecondary,
                  size: 20,
                ),
              ),
        filled: true,
        fillColor: colors.card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: border(
            colors.isDark ? const Color(0xFF657271) : const Color(0xFF818B86)),
        focusedBorder: border(accent, 2),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 2),
        errorMaxLines: 3,
      ),
    );
  }
}
