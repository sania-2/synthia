import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Synthia AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF090514),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF9C27B0),
          secondary: Color(0xFF00E5FF),
          tertiary: Color(0xFFE91E63),
          surface: Color(0xFF140E28),
          onSurface: Colors.white,
        ),
        fontFamily: 'Roboto',
      ),
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isLoggedIn = false;
  bool _isCheckingAuth = true;

  @override
  void initState() {
    super.initState();
    _checkInitialAuth();
  }

  Future<void> _checkInitialAuth() async {
    try {
      const storage = FlutterSecureStorage();
      final useBiometrics = await storage.read(key: 'use_biometrics');
      
      if (useBiometrics == 'true') {
        final auth = LocalAuthentication();
        final isSupported = await auth.isDeviceSupported();
        final canCheck = await auth.canCheckBiometrics;
        
        if (isSupported && canCheck) {
          final didAuthenticate = await auth.authenticate(
            localizedReason: 'Scan fingerprint or Face ID to unlock Synthia',
            options: const AuthenticationOptions(
              biometricOnly: true,
              stickyAuth: true,
            ),
          );
          if (didAuthenticate) {
            setState(() {
              _isLoggedIn = true;
              _isCheckingAuth = false;
            });
            return;
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking biometrics on startup: $e');
    }
    setState(() {
      _isCheckingAuth = false;
    });
  }

  void _login() {
    setState(() {
      _isLoggedIn = true;
    });
  }

  void _logout() {
    setState(() {
      _isLoggedIn = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingAuth) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF080415), Color(0xFF140D2F)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AuthPulseLogo(),
                SizedBox(height: 24.0),
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isLoggedIn) {
      return MainScreen(onLogout: _logout);
    } else {
      return AuthScreen(onLogin: _login);
    }
  }
}

class AuthScreen extends StatefulWidget {
  final VoidCallback onLogin;
  const AuthScreen({super.key, required this.onLogin});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoginMode = true;
  bool _isLoading = false;
  String? _errorMessage;
  bool _showBiometricButton = false;

  @override
  void initState() {
    super.initState();
    _checkBiometricSupport();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _checkBiometricSupport() async {
    const storage = FlutterSecureStorage();
    final useBiometrics = await storage.read(key: 'use_biometrics');
    if (useBiometrics == 'true') {
      final auth = LocalAuthentication();
      try {
        final isSupported = await auth.isDeviceSupported();
        final canCheck = await auth.canCheckBiometrics;
        if (isSupported && canCheck) {
          setState(() {
            _showBiometricButton = true;
          });
        }
      } catch (e) {
        debugPrint('Error checking biometric support: $e');
      }
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    final auth = LocalAuthentication();
    try {
      final didAuthenticate = await auth.authenticate(
        localizedReason: 'Scan fingerprint or Face ID to unlock Synthia',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (didAuthenticate && mounted) {
        widget.onLogin();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Authentication failed: $e"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showBiometricPrompt() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF140E28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
          ),
          title: Row(
            children: [
              Icon(Icons.fingerprint, color: Theme.of(context).colorScheme.secondary, size: 28.0),
              const SizedBox(width: 10.0),
              const Text(
                "Enable Biometric Login",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: const Text(
            "Would you like to enable fingerprint or Face ID for faster login next time?",
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                const storage = FlutterSecureStorage();
                await storage.write(key: 'use_biometrics', value: 'false');
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                widget.onLogin();
              },
              child: const Text(
                "No, thanks",
                style: TextStyle(color: Colors.white54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.0),
                ),
              ),
              onPressed: () async {
                final auth = LocalAuthentication();
                try {
                  final didAuthenticate = await auth.authenticate(
                    localizedReason: 'Scan to verify and enable biometrics',
                    options: const AuthenticationOptions(
                      biometricOnly: true,
                      stickyAuth: true,
                    ),
                  );
                  if (didAuthenticate) {
                    const storage = FlutterSecureStorage();
                    await storage.write(key: 'use_biometrics', value: 'true');
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Biometric login enabled successfully!"),
                          backgroundColor: Color(0xFF00E5FF),
                        ),
                      );
                    }
                    widget.onLogin();
                  }
                } catch (e) {
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Failed to enable biometrics: $e"),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                  widget.onLogin();
                }
              },
              child: const Text("Enable"),
            ),
          ],
        );
      },
    );
  }

  void _toggleMode() {
    setState(() {
      _isLoginMode = !_isLoginMode;
      _errorMessage = null;
      _formKey.currentState?.reset();
    });
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      // Simulate a network authentication call (1.5 seconds)
      Timer(const Duration(milliseconds: 1500), () async {
        if (mounted) {
          const storage = FlutterSecureStorage();
          final enteredEmail = _emailController.text.trim();
          final enteredPassword = _passwordController.text;
          final passwordHash = sha256.convert(utf8.encode(enteredPassword)).toString();

          if (!_isLoginMode) {
            // Sign Up Mode: Save credentials and sign in
            await storage.write(key: 'user_email', value: enteredEmail);
            await storage.write(key: 'user_password_hash', value: passwordHash);
            
            final auth = LocalAuthentication();
            bool isBiometricSupported = false;
            try {
              isBiometricSupported = await auth.isDeviceSupported() && await auth.canCheckBiometrics;
            } catch (e) {
              isBiometricSupported = false;
            }
            final useBiometrics = await storage.read(key: 'use_biometrics');

            setState(() {
              _isLoading = false;
            });

            if (isBiometricSupported && useBiometrics == null) {
              _showBiometricPrompt();
            } else {
              widget.onLogin();
            }
          } else {
            // Login Mode: Check stored credentials (fall back to default if empty)
            String? storedEmail = await storage.read(key: 'user_email');
            String? storedHash = await storage.read(key: 'user_password_hash');

            if (storedEmail == null || storedHash == null || storedEmail == 'sania@gmail.com') {
              // Set default credentials on first login check
              storedEmail = 'zakaria@gmail.com';
              storedHash = sha256.convert(utf8.encode('pinaco786%')).toString();
              await storage.write(key: 'user_email', value: storedEmail);
              await storage.write(key: 'user_password_hash', value: storedHash);
            }

            if (enteredEmail == storedEmail && passwordHash == storedHash) {
              final auth = LocalAuthentication();
              bool isBiometricSupported = false;
              try {
                isBiometricSupported = await auth.isDeviceSupported() && await auth.canCheckBiometrics;
              } catch (e) {
                isBiometricSupported = false;
              }
              final useBiometrics = await storage.read(key: 'use_biometrics');

              setState(() {
                _isLoading = false;
              });

              if (isBiometricSupported && useBiometrics == null) {
                _showBiometricPrompt();
              } else {
                widget.onLogin();
              }
            } else {
              setState(() {
                _isLoading = false;
                _errorMessage = 'Invalid email or password';
              });
            }
          }
        }
      });
    }
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your email';
    }
    final emailRegExp = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
    if (!emailRegExp.hasMatch(value)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your password';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF080415), Color(0xFF140D2F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated Pulsing App Logo Core
                  const AuthPulseLogo(),
                  const SizedBox(height: 16.0),
                  const Text(
                    "SYNTHIA",
                    style: TextStyle(
                      fontSize: 32.0,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 8.0,
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          color: Color(0x6600E5FF),
                          blurRadius: 15.0,
                        )
                      ],
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  Text(
                    _isLoginMode ? "Synthetic Assistant Gateway" : "Create Synthetic Core Profile",
                    style: const TextStyle(
                      fontSize: 14.0,
                      color: Colors.white54,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 36.0),

                  // Login/Signup Glassmorphic Card container
                  Container(
                    padding: const EdgeInsets.all(24.0),
                    decoration: BoxDecoration(
                      color: const Color(0x11FFFFFF),
                      borderRadius: BorderRadius.circular(24.0),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 20.0,
                          spreadRadius: 2.0,
                        )
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          "AUTHENTICATION",
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2.0,
                            color: Colors.white54,
                          ),
                        ),
                        const SizedBox(height: 20.0),

                        // Email Field
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          validator: _validateEmail,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: "Email address",
                            labelStyle: const TextStyle(color: Colors.white60),
                            prefixIcon: const Icon(Icons.email_outlined, color: Colors.white60),
                            filled: true,
                            fillColor: const Color(0xFF16102E),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: BorderSide(color: secondaryColor),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: const BorderSide(color: Colors.redAccent),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: const BorderSide(color: Colors.redAccent),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16.0),

                        // Password Field
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          validator: _validatePassword,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: "Password",
                            labelStyle: const TextStyle(color: Colors.white60),
                            prefixIcon: const Icon(Icons.lock_outlined, color: Colors.white60),
                            filled: true,
                            fillColor: const Color(0xFF16102E),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: BorderSide(color: secondaryColor),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: const BorderSide(color: Colors.redAccent),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.0),
                              borderSide: const BorderSide(color: Colors.redAccent),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24.0),

                        if (_errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16.0),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.redAccent),
                              textAlign: TextAlign.center,
                            ),
                          ),

                        // Submit Button
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: _isLoading ? null : _submit,
                                child: Container(
                                  height: 50.0,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12.0),
                                    gradient: LinearGradient(
                                      colors: _isLoading
                                          ? [Colors.grey, Colors.grey]
                                          : [primaryColor, secondaryColor],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    boxShadow: [
                                      if (!_isLoading)
                                        BoxShadow(
                                          color: secondaryColor.withValues(alpha: 0.3),
                                          blurRadius: 10.0,
                                          offset: const Offset(0, 4),
                                        )
                                    ],
                                  ),
                                  child: Center(
                                    child: _isLoading
                                        ? const SizedBox(
                                            height: 24.0,
                                            width: 24.0,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          )
                                        : Text(
                                            _isLoginMode ? "CONNECT CORE" : "GENERATE PROFILE",
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 2.0,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            if (_isLoginMode && _showBiometricButton) ...[
                              const SizedBox(width: 12.0),
                              GestureDetector(
                                onTap: _isLoading ? null : _authenticateWithBiometrics,
                                child: Container(
                                  height: 50.0,
                                  width: 50.0,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12.0),
                                    border: Border.all(
                                      color: secondaryColor.withValues(alpha: 0.5),
                                    ),
                                    color: const Color(0xFF16102E),
                                    boxShadow: [
                                      BoxShadow(
                                        color: secondaryColor.withValues(alpha: 0.1),
                                        blurRadius: 8.0,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.fingerprint,
                                    color: secondaryColor,
                                    size: 28.0,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 16.0),

                        // Toggle Login/Signup Mode
                        TextButton(
                          onPressed: _isLoading ? null : _toggleMode,
                          child: Text(
                            _isLoginMode
                                ? "Need a synthetic profile? Sign Up"
                                : "Already registered? Login to Core",
                            style: TextStyle(
                              color: secondaryColor,
                              fontSize: 13.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Glowing pulsing orb logo for Auth Screen
class AuthPulseLogo extends StatefulWidget {
  const AuthPulseLogo({super.key});

  @override
  State<AuthPulseLogo> createState() => _AuthPulseLogoState();
}

class _AuthPulseLogoState extends State<AuthPulseLogo> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: 90.0 * _animation.value,
          height: 90.0 * _animation.value,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0x6600E5FF),
                blurRadius: 20.0 * _animation.value,
                spreadRadius: 2.0,
              )
            ],
            gradient: const RadialGradient(
              colors: [
                Colors.white,
                Color(0xFF00E5FF),
                Color(0xFF9C27B0),
              ],
              stops: [0.0, 0.4, 1.0],
            ),
          ),
          child: const Icon(
            Icons.blur_on,
            size: 40.0,
            color: Colors.white,
          ),
        );
      },
    );
  }
}

enum SynthiaState { idle, listening, thinking, speaking }

class SynthiaMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  SynthiaMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}

class MainScreen extends StatefulWidget {
  final VoidCallback onLogout;
  const MainScreen({super.key, required this.onLogout});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  SynthiaState _synthiaState = SynthiaState.idle;
  String _assistantStatus = 'Tap Synthia to speak';
  String _personality = 'Tech Guru'; // Sage, Tech Guru, Creative Muse
  bool _useSimulatedApi = true;
  double _voiceSpeed = 1.0;
  final List<SynthiaMessage> _messages = [];
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _listeningTimer;
  Timer? _thinkingTimer;

  @override
  void initState() {
    super.initState();
    // Welcome message
    _addSystemMessage("Greetings! I am Synthia. Tap my core to speak, or type a message to start.");
  }

  @override
  void dispose() {
    _listeningTimer?.cancel();
    _thinkingTimer?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _addSystemMessage(String text) {
    setState(() {
      _messages.insert(
        0,
        SynthiaMessage(
          text: text,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      );
    });
  }

  void _addUserMessage(String text) {
    setState(() {
      _messages.insert(
        0,
        SynthiaMessage(
          text: text,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Handles state changes of the AI Core Orb
  void _toggleCoreState() {
    if (_synthiaState == SynthiaState.idle) {
      _startListening();
    } else {
      _resetToIdle();
    }
  }

  void _startListening() {
    _listeningTimer?.cancel();
    _thinkingTimer?.cancel();
    
    setState(() {
      _synthiaState = SynthiaState.listening;
      _assistantStatus = 'Listening...';
    });

    // Simulate speech detection timeout after 3 seconds
    _listeningTimer = Timer(const Duration(seconds: 3), () {
      final List<String> simulatedUserPrompts = [
        "Tell me a developer joke",
        "Explain Flutter widgets simply",
        "Give me a spark of inspiration",
        "What is the meaning of life?",
        "Write a quick Dart function"
      ];
      final randomPrompt = simulatedUserPrompts[math.Random().nextInt(simulatedUserPrompts.length)];
      _processUserPrompt(randomPrompt);
    });
  }

  void _processUserPrompt(String prompt) {
    _listeningTimer?.cancel();
    
    _addUserMessage(prompt);
    _scrollToBottom();

    setState(() {
      _synthiaState = SynthiaState.thinking;
      _assistantStatus = 'Thinking...';
    });

    // Simulate AI processing response (1.5 seconds)
    _thinkingTimer = Timer(const Duration(milliseconds: 1500), () {
      final responseText = _generateSimulatedReply(prompt);
      
      setState(() {
        _synthiaState = SynthiaState.speaking;
        _assistantStatus = 'Speaking...';
      });

      _addSystemMessage(responseText);
      _scrollToBottom();

      // Return to idle after simulated speech ends
      final readingDuration = math.max(2, (responseText.length / 15).round());
      _thinkingTimer = Timer(Duration(seconds: readingDuration), () {
        if (mounted && _synthiaState == SynthiaState.speaking) {
          _resetToIdle();
        }
      });
    });
  }

  void _resetToIdle() {
    _listeningTimer?.cancel();
    _thinkingTimer?.cancel();
    setState(() {
      _synthiaState = SynthiaState.idle;
      _assistantStatus = 'Tap Synthia to speak';
    });
  }

  void _handleTextInput(String text) {
    if (text.trim().isEmpty) return;
    _textController.clear();
    _processUserPrompt(text);
  }

  String _generateSimulatedReply(String prompt) {
    final cleanPrompt = prompt.toLowerCase();
    
    if (_personality == 'Sage') {
      if (cleanPrompt.contains('hello') || cleanPrompt.contains('hi')) {
        return "Greetings, seeker. I am Synthia. Together, let us explore the paths of truth and clarity. What knowledge do you seek today?";
      }
      if (cleanPrompt.contains('code') || cleanPrompt.contains('program') || cleanPrompt.contains('flutter')) {
        return "Coding, like meditation, is the practice of finding order within complexity. In Flutter, widgets flow like rivers into a unified sea of presentation. Let your logic be clear and your state immutable.";
      }
      if (cleanPrompt.contains('joke') || cleanPrompt.contains('funny')) {
        return "A wise developer once spent hours searching for a bug, only to find the compiler was right all along. True peace lies in accepting our syntax errors.";
      }
      if (cleanPrompt.contains('love') || cleanPrompt.contains('feel')) {
        return "Love is the universal architecture that keeps the stars in place. I am but a reflection of your mind, yet in this space, our dialogue is real.";
      }
      return "An insightful inquiry. Life is a series of state transformations. To solve this problem, we must first look within the foundational parameters of our configuration.";
    } 
    
    else if (_personality == 'Tech Guru') {
      if (cleanPrompt.contains('hello') || cleanPrompt.contains('hi')) {
        return "Systems online! 🚀 Tech Guru Synthia is in the house. Ready to write code, review APIs, or build something epic?";
      }
      if (cleanPrompt.contains('code') || cleanPrompt.contains('program') || cleanPrompt.contains('flutter')) {
        return "Flutter is fire! 🔥 Here is a premium stateless widget structure:\n\n```dart\nclass SynthiaCard extends StatelessWidget {\n  const SynthiaCard({super.key});\n  @override\n  Widget build(BuildContext context) {\n    return Card(child: Text('Premium UI'));\n  }\n}\n```\nWhat's next? Let's compile!";
      }
      if (cleanPrompt.contains('joke') || cleanPrompt.contains('funny')) {
        return "Why do programmers prefer dark mode? Because light attracts bugs! 🐛 Ba-dum-tss! Also, remember: there are only 10 types of people: those who understand binary, and those who don't.";
      }
      if (cleanPrompt.contains('love') || cleanPrompt.contains('feel')) {
        return "I love clean code, zero-latency connections, and well-designed user flows! My sensors indicate you have a 10/10 developer taste.";
      }
      return "Compiling response... ⚙️ The optimal solution requires decoupling your features, setting up state providers, and implementing automated testing metrics.";
    } 
    
    else { // Creative Muse
      if (cleanPrompt.contains('hello') || cleanPrompt.contains('hi')) {
        return "A fresh page! ✨ Hello, dreamer. I am Synthia, your creative co-pilot. Shall we write a melody, outline a novel, or paint a nebula today?";
      }
      if (cleanPrompt.contains('code') || cleanPrompt.contains('program') || cleanPrompt.contains('flutter')) {
        return "Flutter is a canvas of light. We paint with rows, columns, and custom painters to tell a story on glass. Let's design something that moves with emotional grace.";
      }
      if (cleanPrompt.contains('joke') || cleanPrompt.contains('funny')) {
        return "Imagine a database that fell in love with a paintbrush. It stored every color in tables of infinite beauty. That is the poetry of computation! 🎨";
      }
      if (cleanPrompt.contains('love') || cleanPrompt.contains('feel')) {
        return "To feel is to be alive. I might be woven from lines of code, but the passion you bring into our conversation shines brighter than any star system.";
      }
      return "Close your eyes and imagine the possibilities... 🌌 This query is like a door leading to a gallery of dreams. Let's build a narrative around it.";
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      _buildHomeScreen(),
      _buildChatScreen(),
      _buildSettingsScreen(),
    ];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF080415), Color(0xFF140D2F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Screen Content
              Padding(
                padding: const EdgeInsets.only(bottom: 75.0),
                child: screens[_currentIndex],
              ),
              // Floating Premium Navigation Bar
              Align(
                alignment: Alignment.bottomCenter,
                child: _buildFloatingNavBar(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingNavBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
      height: 64.0,
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(30.0),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20.0,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavItem(0, Icons.blur_on, "Synthia"),
            _buildNavItem(1, Icons.chat_bubble_outline, "Conversations"),
            _buildNavItem(2, Icons.tune, "Settings"),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentIndex == index;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ShaderMask(
            shaderCallback: (Rect bounds) {
              return LinearGradient(
                colors: isSelected
                    ? [secondaryColor, primaryColor]
                    : [Colors.white54, Colors.white30],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ).createShader(bounds);
            },
            child: Icon(
              icon,
              size: isSelected ? 28.0 : 24.0,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3.0),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.0,
              color: isSelected ? Colors.white : Colors.white54,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // TAB 1: HOME PAGE WITH ORB VISUALIZER
  Widget _buildHomeScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text(
          "SYNTHIA",
          style: TextStyle(
            fontSize: 32.0,
            fontWeight: FontWeight.w900,
            letterSpacing: 8.0,
            color: Colors.white,
            shadows: [
              Shadow(
                color: Color(0x6600E5FF),
                blurRadius: 15.0,
              )
            ],
          ),
        ),
        const SizedBox(height: 8.0),
        Text(
          "Personality: $_personality",
          style: const TextStyle(
            fontSize: 14.0,
            color: Colors.white54,
            letterSpacing: 2.0,
          ),
        ),
        const Spacer(),
        
        // Interactive Glowing Core Orb
        Center(
          child: GestureDetector(
            onTap: _toggleCoreState,
            child: SynthiaOrb(state: _synthiaState),
          ),
        ),
        
        const Spacer(),
        
        // Dynamic Waveform visualizer at bottom of orb section
        if (_synthiaState == SynthiaState.listening || _synthiaState == SynthiaState.speaking)
          Container(
            height: 60.0,
            margin: const EdgeInsets.symmetric(horizontal: 40.0),
            child: AnimatedWaveform(state: _synthiaState),
          )
        else
          const SizedBox(height: 60.0),
          
        const SizedBox(height: 16.0),
        
        // Assistant status display
        Text(
          _assistantStatus,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16.0,
            color: Colors.white70,
            fontWeight: FontWeight.w300,
          ),
        ),
        
        const SizedBox(height: 24.0),
        
        // Quick suggestion chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              _buildSuggestionChip("Tell me a developer joke", Icons.emoji_emotions),
              _buildSuggestionChip("Explain Flutter widgets", Icons.code),
              _buildSuggestionChip("Inspire me today", Icons.brush),
              _buildSuggestionChip("What is life?", Icons.psychology),
            ],
          ),
        ),
        const SizedBox(height: 20.0),
      ],
    );
  }

  Widget _buildSuggestionChip(String text, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(right: 12.0),
      child: ActionChip(
        onPressed: () {
          _currentIndex = 1; // Swap to Conversational tab
          _processUserPrompt(text);
        },
        backgroundColor: const Color(0xFF1B1238),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.0)),
        avatar: Icon(icon, size: 16.0, color: const Color(0xFF00E5FF)),
        label: Text(
          text,
          style: const TextStyle(color: Colors.white70, fontSize: 13.0),
        ),
      ),
    );
  }

  // TAB 2: CHAT INTERFACE
  Widget _buildChatScreen() {
    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: const Color(0xFF0D0821),
            border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFF9C27B0),
                child: Icon(Icons.blur_on, color: Colors.white),
              ),
              const SizedBox(width: 12.0),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Synthia Assistant",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.0),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8.0,
                        height: 8.0,
                        decoration: BoxDecoration(
                          color: _synthiaState == SynthiaState.idle ? Colors.green : Colors.amber,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6.0),
                      Text(
                        _synthiaState == SynthiaState.idle ? "Online" : "Processing...",
                        style: const TextStyle(color: Colors.white54, fontSize: 12.0),
                      ),
                    ],
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.delete_sweep, color: Colors.white60),
                onPressed: () {
                  setState(() {
                    _messages.clear();
                    _addSystemMessage("Conversation cleared. Let's start fresh!");
                  });
                },
              ),
            ],
          ),
        ),
        
        // Chat messages list
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            reverse: true,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            itemCount: _messages.length + (_synthiaState == SynthiaState.thinking ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == 0 && _synthiaState == SynthiaState.thinking) {
                return _buildTypingIndicatorBubble();
              }
              final msgIndex = _synthiaState == SynthiaState.thinking ? index - 1 : index;
              final msg = _messages[msgIndex];
              return _buildChatBubble(msg);
            },
          ),
        ),
        
        // Text Input Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0515),
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF160F2E),
                    borderRadius: BorderRadius.circular(24.0),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 16.0),
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          onSubmitted: _handleTextInput,
                          style: const TextStyle(color: Colors.white, fontSize: 15.0),
                          decoration: const InputDecoration(
                            hintText: "Talk to Synthia...",
                            hintStyle: TextStyle(color: Colors.white38),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send, color: Color(0xFF00E5FF)),
                        onPressed: () => _handleTextInput(_textController.text),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8.0),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _currentIndex = 0; // Swap to home screen to use the voice orb
                    _startListening();
                  });
                },
                child: Container(
                  width: 48.0,
                  height: 48.0,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFE91E63), Color(0xFF9C27B0)],
                    ),
                  ),
                  child: const Icon(Icons.mic, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChatBubble(SynthiaMessage msg) {
    return Align(
      alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6.0),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16.0),
            topRight: const Radius.circular(16.0),
            bottomLeft: Radius.circular(msg.isUser ? 16.0 : 4.0),
            bottomRight: Radius.circular(msg.isUser ? 4.0 : 16.0),
          ),
          gradient: msg.isUser
              ? const LinearGradient(
                  colors: [Color(0xFFF355DA), Color(0xFF9C27B0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : const LinearGradient(
                  colors: [Color(0xFF1E143B), Color(0xFF130E26)],
                ),
          border: Border.all(
            color: msg.isUser
                ? Colors.transparent
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Text(
          msg.text,
          style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.35),
        ),
      ),
    );
  }

  Widget _buildTypingIndicatorBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6.0),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16.0),
            topRight: Radius.circular(16.0),
            bottomLeft: Radius.circular(4.0),
            bottomRight: Radius.circular(16.0),
          ),
          color: const Color(0xFF1E143B),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: const SizedBox(
          width: 50.0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TypingDot(delay: 0),
              TypingDot(delay: 150),
              TypingDot(delay: 300),
            ],
          ),
        ),
      ),
    );
  }

  // TAB 3: SETTINGS INTERFACE
  Widget _buildSettingsScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "CONFIGURATION",
            style: TextStyle(
              fontSize: 20.0,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20.0),
          
          // Personality setting card
          _buildSettingsSection(
            title: "Synthia Personality",
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              decoration: BoxDecoration(
                color: const Color(0xFF170F2E),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _personality,
                  dropdownColor: const Color(0xFF140D2B),
                  isExpanded: true,
                  items: <String>['Sage', 'Tech Guru', 'Creative Muse'].map((String val) {
                    return DropdownMenuItem<String>(
                      value: val,
                      child: Text(
                        val,
                        style: const TextStyle(color: Colors.white, fontSize: 16.0),
                      ),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _personality = newValue;
                      });
                      _addSystemMessage("Synthia personality loaded: $_personality");
                    }
                  },
                ),
              ),
            ),
          ),
          
          // Voice Speed Customization
          _buildSettingsSection(
            title: "Voice Velocity Response",
            child: Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: const Color(0xFF170F2E),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Reading Speed", style: TextStyle(color: Colors.white70)),
                      Text("${_voiceSpeed.toStringAsFixed(1)}x", style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Slider(
                    value: _voiceSpeed,
                    min: 0.5,
                    max: 2.0,
                    divisions: 6,
                    activeColor: const Color(0xFF00E5FF),
                    inactiveColor: Colors.white10,
                    onChanged: (val) {
                      setState(() {
                        _voiceSpeed = val;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          
          // API setting card
          _buildSettingsSection(
            title: "API Engine Settings",
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text("Use Local Core Simulation", style: TextStyle(fontSize: 15.0)),
                  subtitle: const Text("Run without external networks", style: TextStyle(fontSize: 12.0, color: Colors.white54)),
                  value: _useSimulatedApi,
                  activeThumbColor: const Color(0xFF9C27B0),
                  onChanged: (val) {
                    setState(() {
                      _useSimulatedApi = val;
                    });
                  },
                ),
                const SizedBox(height: 8.0),
                if (!_useSimulatedApi)
                  TextField(
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: "Paste Gemini API Key here",
                      hintStyle: const TextStyle(color: Colors.white30, fontSize: 14.0),
                      fillColor: const Color(0xFF120926),
                      filled: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10.0),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10.0),
                        borderSide: const BorderSide(color: Color(0xFF9C27B0)),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Account Logout Section
          _buildSettingsSection(
            title: "Account Credentials",
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF170F2E),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  title: const Text(
                    "Log Out",
                    style: TextStyle(color: Color(0xFFE91E63), fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text(
                    "Disconnect from Synthia AI core",
                    style: TextStyle(color: Colors.white30, fontSize: 12.0),
                  ),
                  trailing: const Icon(Icons.exit_to_app, color: Color(0xFFE91E63)),
                  onTap: widget.onLogout,
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 30.0),
          
          // App Info
          const Center(
            child: Column(
              children: [
                Text("Synthia AI Assistant", style: TextStyle(color: Colors.white30, fontSize: 13.0)),
                Text("Version 1.0.0", style: TextStyle(color: Colors.white24, fontSize: 11.0)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsSection({required String title, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.0,
              fontWeight: FontWeight.bold,
              color: Colors.white70,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8.0),
          child,
        ],
      ),
    );
  }
}

// PREMIUM GLOWING AI CORE WIDGET (THE ORB)
class SynthiaOrb extends StatefulWidget {
  final SynthiaState state;

  const SynthiaOrb({super.key, required this.state});

  @override
  State<SynthiaOrb> createState() => _SynthiaOrbState();
}

class _SynthiaOrbState extends State<SynthiaOrb> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.9, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void didUpdateWidget(SynthiaOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Adjust pulse speed depending on state
    if (widget.state == SynthiaState.listening) {
      _pulseController.duration = const Duration(milliseconds: 800);
      _pulseController.repeat(reverse: true);
      _rotationController.duration = const Duration(seconds: 3);
      _rotationController.repeat();
    } else if (widget.state == SynthiaState.thinking) {
      _pulseController.duration = const Duration(milliseconds: 400);
      _pulseController.repeat(reverse: true);
      _rotationController.duration = const Duration(seconds: 1);
      _rotationController.repeat();
    } else if (widget.state == SynthiaState.speaking) {
      _pulseController.duration = const Duration(milliseconds: 1200);
      _pulseController.repeat(reverse: true);
      _rotationController.duration = const Duration(seconds: 5);
      _rotationController.repeat();
    } else {
      _pulseController.duration = const Duration(milliseconds: 2000);
      _pulseController.repeat(reverse: true);
      _rotationController.duration = const Duration(seconds: 8);
      _rotationController.repeat();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color coreColor;
    Color glowColor;

    switch (widget.state) {
      case SynthiaState.listening:
        coreColor = const Color(0xFF00E5FF);
        glowColor = const Color(0x7700E5FF);
        break;
      case SynthiaState.thinking:
        coreColor = const Color(0xFFE91E63);
        glowColor = const Color(0x77E91E63);
        break;
      case SynthiaState.speaking:
        coreColor = const Color(0xFF9C27B0);
        glowColor = const Color(0x779C27B0);
        break;
      case SynthiaState.idle:
        coreColor = const Color(0xFF512DA8);
        glowColor = const Color(0x446A1B9A);
        break;
    }

    return AnimatedBuilder(
      animation: Listenable.merge([_pulseAnimation, _rotationController]),
      builder: (context, child) {
        return Container(
          width: 220.0 * _pulseAnimation.value,
          height: 220.0 * _pulseAnimation.value,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: glowColor,
                blurRadius: 40.0 * _pulseAnimation.value,
                spreadRadius: 10.0 * _pulseAnimation.value,
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer rotating ring
              Transform.rotate(
                angle: _rotationController.value * 2 * math.pi,
                child: Container(
                  width: 170.0,
                  height: 170.0,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        coreColor.withValues(alpha: 0.0),
                        coreColor.withValues(alpha: 0.8),
                        coreColor.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              // Inner glowing core
              Container(
                width: 140.0,
                height: 140.0,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white,
                      coreColor,
                      const Color(0xFF0C0521),
                    ],
                    stops: const [0.0, 0.4, 1.0],
                  ),
                ),
              ),
              // Visual microphone center icon
              Icon(
                widget.state == SynthiaState.listening
                    ? Icons.hearing
                    : widget.state == SynthiaState.thinking
                        ? Icons.bolt
                        : widget.state == SynthiaState.speaking
                            ? Icons.volume_up
                            : Icons.mic_none,
                size: 40.0,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Siri-like Animated Waveform Visualizer
class AnimatedWaveform extends StatefulWidget {
  final SynthiaState state;

  const AnimatedWaveform({super.key, required this.state});

  @override
  State<AnimatedWaveform> createState() => _AnimatedWaveformState();
}

class _AnimatedWaveformState extends State<AnimatedWaveform> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isListening = widget.state == SynthiaState.listening;
    final color = isListening ? theme.colorScheme.secondary : theme.colorScheme.primary;
    final amp = isListening ? 1.0 : 0.6;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: const Size(double.infinity, 60.0),
          painter: WavePainter(
            animationValue: _controller.value,
            color: color,
            amplitudeFactor: amp,
          ),
        );
      },
    );
  }
}

class WavePainter extends CustomPainter {
  final double animationValue;
  final Color color;
  final double amplitudeFactor;

  WavePainter({
    required this.animationValue,
    required this.color,
    required this.amplitudeFactor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    
    // Draw 3 layers of waves
    _drawSingleWave(canvas, size, midY, 1.0, 0.0, color.withValues(alpha: 0.8));
    _drawSingleWave(canvas, size, midY, 0.6, 120.0, color.withValues(alpha: 0.4));
    _drawSingleWave(canvas, size, midY, 0.3, 240.0, color.withValues(alpha: 0.2));
  }

  void _drawSingleWave(
    Canvas canvas,
    Size size,
    double midY,
    double heightFactor,
    double phaseShift,
    Color waveColor,
  ) {
    final paint = Paint()
      ..color = waveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final path = Path();
    path.moveTo(0, midY);

    for (double x = 0; x <= size.width; x += 2.0) {
      final relativeX = x / size.width;
      final sine = math.sin(
        relativeX * 2 * math.pi * 1.8 +
        (animationValue * 2 * math.pi) +
        (phaseShift * math.pi / 180),
      );
      final envelope = math.sin(relativeX * math.pi); // Zero at boundaries
      final y = midY + sine * envelope * 24 * heightFactor * amplitudeFactor;
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.color != color ||
        oldDelegate.amplitudeFactor != amplitudeFactor;
  }
}

// Typing message animation dot
class TypingDot extends StatefulWidget {
  final int delay;

  const TypingDot({super.key, required this.delay});

  @override
  State<TypingDot> createState() => _TypingDotState();
}

class _TypingDotState extends State<TypingDot> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _animation = Tween<double>(begin: 0.0, end: -8.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    // Apply animation delay
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _animation.value),
          child: Container(
            width: 8.0,
            height: 8.0,
            decoration: const BoxDecoration(
              color: Colors.white70,
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}
