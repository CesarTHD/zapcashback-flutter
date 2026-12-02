import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/feedback.dart';
import '../data/auth_repository.dart';
import 'auth_controller.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _remember = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_username.text, _password.text, remember: _remember);
      // O roteador redireciona ao detectar a sessão.
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível entrar. Tente novamente.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notice = ref.watch(authControllerProvider.select((state) => state.message));
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return Scaffold(
      body: Row(
        children: [
          if (wide) const Expanded(child: _BrandPanel()),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: AutofillGroup(
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!wide) ...[
                                const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [BrandMark(size: 40), SizedBox(width: 10), BrandName(size: 22)],
                                ),
                                const SizedBox(height: 24),
                              ],
                              const Text('Bem-vindo(a) de volta', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              const Text('Acesse sua conta', style: TextStyle(color: AppColors.muted)),
                              const SizedBox(height: 22),
                              if (notice != null && _error == null) ...[
                                MessageBanner(notice, tone: BannerTone.info),
                                const SizedBox(height: 14),
                              ],
                              TextFormField(
                                controller: _username,
                                enabled: !_loading,
                                autofillHints: const [AutofillHints.username, AutofillHints.email],
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                    labelText: 'Usuário', hintText: 'seu_usuario', prefixIcon: Icon(Icons.person_outline)),
                                validator: (value) => (value ?? '').trim().isEmpty ? 'Informe o usuário' : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _password,
                                enabled: !_loading,
                                obscureText: _obscure,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Senha',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure ? 'Mostrar senha' : 'Ocultar senha',
                                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                validator: (value) => (value ?? '').isEmpty ? 'Informe a senha' : null,
                              ),
                              const SizedBox(height: 6),
                              CheckboxListTile(
                                value: _remember,
                                onChanged: _loading ? null : (value) => setState(() => _remember = value ?? true),
                                contentPadding: EdgeInsets.zero,
                                controlAffinity: ListTileControlAffinity.leading,
                                dense: true,
                                title: const Text('Lembrar de mim'),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 4),
                                MessageBanner(_error!),
                              ],
                              const SizedBox(height: 14),
                              FilledButton(
                                onPressed: _loading ? null : _submit,
                                child: Text(_loading ? 'Conectando…' : 'Entrar'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.sidebar, Color(0xFF16734C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      padding: const EdgeInsets.all(48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [BrandMark(size: 42), SizedBox(width: 12), BrandName(color: Colors.white, size: 24)]),
          const Spacer(),
          const Text(
            'Fidelize seus clientes\ncom o cashback do seu ERP.',
            style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w700, height: 1.2),
          ),
          const SizedBox(height: 18),
          Text(
            'Acompanhe vendas, saldos e resgates do ERP SAT e envie campanhas pelo WhatsApp para quem autorizou.',
            style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 17, height: 1.5),
          ),
          const Spacer(),
          Text('© ${DateTime.now().year} SAT Cashback', style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 13)),
        ],
      ),
    );
  }
}
