import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/theme_provider.dart';
import '../services/socket_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  // Static flag to prevent Home Screen flash during Sign Up -> Sign Out flow
  static final ValueNotifier<bool> isSigningUp = ValueNotifier<bool>(false);

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();

  bool _isLogin = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    // 1. Basic Validation
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = "Please enter both email and password.";
      });
      return;
    }

    if (!_isLogin && _usernameController.text.trim().isEmpty) {
      setState(() {
        _errorMessage = "Please enter a username.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isLogin) {
        // Log In
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        // Sign Up
        AuthScreen.isSigningUp.value = true; // Prevent visual switch to Home

        final userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);

        // Update Display Name
        if (_usernameController.text.isNotEmpty) {
          await userCredential.user?.updateDisplayName(
            _usernameController.text.trim(),
          );
          await userCredential.user?.reload();
        }

        // Requested Flow: Show message then go to sign in page
        await FirebaseAuth.instance.signOut();

        // Allow normal flow again
        AuthScreen.isSigningUp.value = false;

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Account created successfully! Please sign in."),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {
            _isLogin = true;
            _passwordController.clear();
          });
          return;
        }
      }
    } on FirebaseAuthException catch (e) {
      AuthScreen.isSigningUp.value = false; // Reset on error
      String errorText;

      // 2. Specific Error Mapping
      switch (e.code) {
        case 'invalid-email':
          errorText = "The email address is not valid.";
          break;
        case 'user-disabled':
          errorText = "This user has been disabled.";
          break;
        case 'user-not-found':
          errorText = "No user found with this email.";
          break;
        case 'wrong-password':
          errorText = "Incorrect password.";
          break;
        case 'invalid-credential':
          errorText = "Invalid email or password.";
          break; // Newer Firebase error for login
        case 'email-already-in-use':
          errorText = "An account already exists with this email.";
          break;
        case 'operation-not-allowed':
          errorText = "Operation not allowed.";
          break;
        case 'weak-password':
          errorText = "Password is too weak.";
          break;
        default:
          errorText = e.message ?? "Authentication failed.";
      }

      setState(() {
        _errorMessage = errorText;
      });
    } catch (e) {
      AuthScreen.isSigningUp.value = false; // Reset on error
      setState(() {
        _errorMessage = "An unexpected error occurred: $e";
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showServerSettings(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final currentUrl = prefs.getString('server_url') ?? 'http://localhost:3000';
    final urlController = TextEditingController(text: currentUrl);

    if (!mounted) return;

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Server Connection"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "To connect on a real device, use Ngrok or a public URL.",
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: urlController,
                  decoration: const InputDecoration(
                    labelText: "Socket Server URL",
                    border: OutlineInputBorder(),
                    hintText: "https://your-ngrok-url.app",
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () async {
                  await prefs.setString(
                    'server_url',
                    urlController.text.trim(),
                  );
                  // ignore: use_build_context_synchronously
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Server URL Updated. Please Restart App."),
                    ),
                  );
                },
                child: const Text("Save"),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final theme = Theme.of(context);

    // Dynamic background gradient
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors:
          isDark
              ? [
                const Color(0xFF0F2027),
                const Color(0xFF203A43),
                const Color(0xFF2C5364),
              ]
              : [
                const Color(0xFFbdc3c7),
                const Color(0xFF2c3e50),
              ], // Light mode gets a cool grey->blue
    );

    // If light mode, maybe a brighter gradient
    final lightGradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)], // Purple to Deep Blue
    );

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: isDark ? gradient : lightGradient),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                elevation: 16,
                shadowColor: Colors.black45,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                color: theme.cardColor.withOpacity(
                  0.9,
                ), // Slightly transparent card
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Icon / Logo
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.1,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isLogin
                              ? Icons.lock_open_rounded
                              : Icons.person_add_rounded,
                          size: 48,
                          color: theme.colorScheme.primary,
                        ),
                      ),

                      const SizedBox(height: 16),
                      // Server Settings (Dev)
                      IconButton(
                        icon: const Icon(Icons.settings),
                        tooltip: 'Server Settings',
                        onPressed: () => _showServerSettings(context),
                      ),

                      const SizedBox(height: 24),

                      Text(
                        _isLogin ? "Welcome Back" : "Create Account",
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isLogin
                            ? "Sign in to access your rooms"
                            : "Join the SyncWatch party",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor,
                        ),
                      ),
                      const SizedBox(height: 32),

                      if (!_isLogin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: TextField(
                            controller: _usernameController,
                            decoration: InputDecoration(
                              labelText: "Username",
                              prefixIcon: const Icon(Icons.person),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                            ),
                          ),
                        ),

                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: "Email",
                          prefixIcon: const Icon(Icons.email),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: "Password",
                          prefixIcon: const Icon(Icons.lock),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                        ),
                      ),

                      if (_errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),

                      const SizedBox(height: 24),

                      if (_isLoading)
                        const CircularProgressIndicator()
                      else
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _submit,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
                            ),
                            child: Text(
                              _isLogin ? "Sign In" : "Sign Up",
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isLogin = !_isLogin;
                            _errorMessage = null;
                            _isLoading = false;
                          });
                        },
                        child: Text(
                          _isLogin
                              ? "Don't have an account? Sign Up"
                              : "Already have an account? Sign In",
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
