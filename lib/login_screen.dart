
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:country_code_picker/country_code_picker.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final phone = TextEditingController();
  final otp = TextEditingController();

  String dialCode = '+91';
  String verificationId = '';
  bool codeSent = false;
  bool loading = false;

  Future<void> saveUser(User user) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({
      'uid': user.uid,
      'name': user.displayName ?? 'New User',
      'email': user.email ?? '',
      'phone': user.phoneNumber ?? '',
      'country': 'Unknown',
      'flag': '🌍',
      'bio': '',
      'photoUrl': user.photoURL ?? '',
      'online': true,
      'lastSeen': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> emailLogin(bool signup) async {
    try {
      setState(() => loading = true);

      UserCredential result;

      if (signup) {
        result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text.trim(),
        );
      } else {
        result = await FirebaseAuth.instance
            .signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text.trim(),
        );
      }

      await saveUser(result.user!);
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Login failed');
    } catch (e) {
      showMessage(e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> sendOTP() async {
    final fullPhone = '$dialCode${phone.text.trim()}';

    if (phone.text.trim().isEmpty) {
      showMessage('Enter phone number');
      return;
    }

    setState(() => loading = true);

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: fullPhone,
        verificationCompleted: (credential) async {
          final result = await FirebaseAuth.instance
              .signInWithCredential(credential);
          await saveUser(result.user!);
        },
        verificationFailed: (e) {
          showMessage(e.message ?? 'Phone verification failed');
        },
        codeSent: (id, token) {
          setState(() {
            verificationId = id;
            codeSent = true;
          });
          showMessage('OTP sent');
        },
        codeAutoRetrievalTimeout: (id) {
          verificationId = id;
        },
      );
    } catch (e) {
      showMessage(e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> verifyOTP() async {
    try {
      setState(() => loading = true);

      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otp.text.trim(),
      );

      final result = await FirebaseAuth.instance
          .signInWithCredential(credential);

      await saveUser(result.user!);
    } catch (e) {
      showMessage('Invalid OTP: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    phone.dispose();
    otp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFECE5DD),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Icon(Icons.chat,
                      color: Color(0xFF075E54), size: 55),
                  const SizedBox(height: 8),
                  const Text(
                    'ChatConnect',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF075E54),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password (minimum 6 characters)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (loading) const CircularProgressIndicator(),
                  if (!loading) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => emailLogin(false),
                        child: const Text('Login with Email'),
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => emailLogin(true),
                        child: const Text('Create Email Account'),
                      ),
                    ),
                  ],
                  const Divider(height: 35),
                  const Text('OR PHONE NUMBER'),
                  Row(
                    children: [
                      CountryCodePicker(
                        initialSelection: 'IN',
                        favorite: const ['+91', '+1', '+44', '+971'],
                        onChanged: (country) {
                          dialCode = country.dialCode ?? '+91';
                        },
                      ),
                      Expanded(
                        child: TextField(
                          controller: phone,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone number',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!codeSent)
                    ElevatedButton(
                      onPressed: loading ? null : sendOTP,
                      child: const Text('Send OTP'),
                    ),
                  if (codeSent) ...[
                    TextField(
                      controller: otp,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Enter OTP',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: loading ? null : verifyOTP,
                      child: const Text('Verify OTP'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
