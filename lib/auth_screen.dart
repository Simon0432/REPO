import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  // ✅ вместо имени/фамилии
  final complexCtrl = TextEditingController();

  bool isLogin = true;
  bool loading = false;
  String error = '';

  @override
  void dispose() {
    phoneCtrl.dispose();
    passCtrl.dispose();
    complexCtrl.dispose();
    super.dispose();
  }

  // --- Цветовая палитра ---
  final Color primaryColor = const Color(0xFF1A73E8);
  final Color scaffoldBg = const Color(0xFFF8F9FA);
  final Color textColor = const Color(0xFF202124);

  String _normalizePhone(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 && digits.startsWith('8')) {
      return '7${digits.substring(1)}';
    }
    return digits;
  }

  String _phoneToEmail(String phoneDigits) => '$phoneDigits@phone.local';

  Future<void> submit() async {
    setState(() {
      error = '';
      loading = true;
    });

    final phoneDigits = _normalizePhone(phoneCtrl.text.trim());
    final pass = passCtrl.text.trim();

    if (phoneDigits.isEmpty || pass.isEmpty) {
      setState(() {
        error = 'Заполните телефон и пароль';
        loading = false;
      });
      return;
    }

    try {
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _phoneToEmail(phoneDigits),
          password: pass,
        );
      } else {
        final complexName = complexCtrl.text.trim();
        if (complexName.isEmpty) {
          setState(() {
            error = 'Укажите название комплекса';
            loading = false;
          });
          return;
        }

        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _phoneToEmail(phoneDigits),
          password: pass,
        );

        await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
          'role': 'client',
          'complexName': complexName,
          'phone': phoneDigits,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } on FirebaseAuthException catch (e) {
      setState(() => error = _authErrorText(e));
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String _authErrorText(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Неверный формат';
      case 'user-not-found':
        return 'Пользователь не найден';
      case 'wrong-password':
        return 'Неверный пароль';
      case 'email-already-in-use':
        return 'Телефон уже зарегистрирован';
      case 'weak-password':
        return 'Слишком простой пароль';
      default:
        return 'Ошибка доступа: ${e.code}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: scaffoldBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- Логотип и Заголовок ---
                Center(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.assignment_turned_in_rounded, size: 48, color: primaryColor),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'ДИСПЕТЧЕРСКАЯ',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const Text(
                        'Система приема заявок',
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),

                // --- Форма ---
                Text(
                  isLogin ? 'Вход в систему' : 'Регистрация',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor),
                ),
                const SizedBox(height: 20),

                // ✅ при регистрации просим только комплекс
                if (!isLogin) ...[
                  _buildTextField(complexCtrl, 'Название комплекса', Icons.apartment_rounded),
                  const SizedBox(height: 12),
                ],

                _buildTextField(
                  phoneCtrl,
                  'Номер телефона',
                  Icons.phone_android_rounded,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                _buildTextField(passCtrl, 'Пароль', Icons.lock_open_rounded, isPass: true),

                if (error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                ],

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    onPressed: loading ? null : submit,
                    child: loading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            isLogin ? 'ВОЙТИ' : 'ЗАРЕГИСТРИРОВАТЬСЯ',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),

                const SizedBox(height: 16),

                Center(
                  child: TextButton(
                    onPressed: loading ? null : () => setState(() => isLogin = !isLogin),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(color: Colors.grey, fontSize: 14),
                        children: [
                          TextSpan(text: isLogin ? 'Нет аккаунта? ' : 'Уже есть аккаунт? '),
                          TextSpan(
                            text: isLogin ? 'Создать' : 'Войти',
                            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    bool isPass = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: isPass,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: Icon(icon, color: Colors.blueGrey, size: 20),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
      ),
    );
  }
}
