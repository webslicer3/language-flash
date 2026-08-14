import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:io';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/list_builder_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/profile_screen.dart';
import 'services/friend_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:io';

// Top-level function to handle background messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Ensure Firebase is initialized
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  print('Handling a background message: ${message.messageId}');
  print('Message data: ${message.data}');
  
  if (message.notification != null) {
    print('Background notification: ${message.notification!.title}');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load environment variables
  try {
    await dotenv.load();
    print('Successfully loaded .env file');
  } catch (e) {
    print('Error loading .env file: $e');
  }
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Set the background messaging handler
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LanguageFlash',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: NotificationGate(
        child: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (!snapshot.hasData) {
              return const AuthScreen();
            }

            return const MainScreen();
          },
        ),
      ),
    );
  }
}

class NotificationGate extends StatefulWidget {
  final Widget child;
  const NotificationGate({required this.child, super.key});

  @override
  State<NotificationGate> createState() => _NotificationGateState();
}

class _NotificationGateState extends State<NotificationGate> {
  @override
  void initState() {
    super.initState();
    _setupNotifications();
  }

  Future<void> _setupNotifications() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final data = userDoc.data() as Map<String, dynamic>?;
    final notificationsEnabled = data?['notificationsEnabled'] ?? true;
    if (!notificationsEnabled) return;

    print('Setting up notifications for user: ${user.uid}');

    // Request permissions
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    
    print('Permission status: ${settings.authorizationStatus}');
    
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      print('Notification permissions not granted');
      return;
    }

    // Set up message handlers first
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Got a message whilst in the foreground!');
      print('Message data: ${message.data}');
      
      if (message.notification != null) {
        print('Message also contained a notification: ${message.notification}');
        final notification = message.notification!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(notification.title ?? 'Notification'),
            backgroundColor: Colors.blue,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    });
    
    // Handle notification taps when app is opened from background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      if (!mounted) return;
      print('App opened from background notification: ${message.messageId}');
      print('Message data: ${message.data}');
      final screen = message.data['screen'];
      if (screen == 'friendRequests') {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const ProfileScreen(initialTab: 'requests'),
          ),
        );
      } else if (screen == 'practice') {
        // Navigate to dashboard for practice reminders
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => const MainScreen(),
          ),
          (route) => false,
        );
      }
      if (message.notification != null) {
        print('Notification that opened app: ${message.notification!.title}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Opened from: ${message.notification!.title}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    });
    
    // Check if app was opened from a notification when it was terminated
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null && mounted) {
      print('App opened from terminated state by notification: ${initialMessage.messageId}');
      print('Initial message data: ${initialMessage.data}');
      final screen = initialMessage.data['screen'];
      if (screen == 'friendRequests') {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const ProfileScreen(initialTab: 'requests'),
          ),
        );
      } else if (screen == 'practice') {
        // Navigate to dashboard for practice reminders
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => const MainScreen(),
          ),
          (route) => false,
        );
      }
      if (initialMessage.notification != null) {
        print('Initial notification: ${initialMessage.notification!.title}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Opened from: ${initialMessage.notification!.title}'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
    
    // Listen for token refresh
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      print('FCM token refreshed: $token');
      _saveFCMToken(user.uid, token);
    });

    // Get and save FCM token with retry logic
    await _getAndSaveFCMToken(user.uid);
  }

  Future<void> _getAndSaveFCMToken(String userId) async {
    int retryCount = 0;
    const maxRetries = 5;
    
    while (retryCount < maxRetries) {
      try {
        print('Attempt ${retryCount + 1} to get FCM token...');
        
        // Wait progressively longer between attempts
        if (retryCount > 0) {
          await Future.delayed(Duration(seconds: 3 * retryCount));
        }
        
        // Try to get APNS token first
        final apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        print('APNS token on attempt ${retryCount + 1}: ${apnsToken != null ? "available" : "null"}');
        
        // Try to get FCM token
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null) {
          print('Your FCM token: $token'); // Print the token for easy copy-paste
          print('Successfully got FCM token on attempt ${retryCount + 1}');
          await _saveFCMToken(userId, token);
          return; // Success, exit the loop
        } else {
          print('FCM token is null on attempt ${retryCount + 1}');
        }
      } catch (e) {
        print('Error getting FCM token on attempt ${retryCount + 1}: $e');
        
        // If it's the APNS error, wait longer
        if (e.toString().contains('apns-token-not-set')) {
          print('APNS token not set, waiting longer...');
          await Future.delayed(const Duration(seconds: 5));
        }
      }
      
      retryCount++;
    }
    
    // If we get here, all attempts failed
    print('Failed to get FCM token after $maxRetries attempts.');
    print('This might be due to:');
    print('1. Network connectivity issues');
    print('2. Firebase project configuration');
    print('3. iOS device settings');
    print('The app will continue to work, but notifications may not be received.');
  }

  Future<void> _saveFCMToken(String userId, String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .update({'fcmToken': token});
      print('FCM token saved successfully');
    } catch (e) {
      print('Error saving FCM token: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  final List<Widget> _screens = [
    const DashboardScreen(),
    const HomeScreen(),
    const ListBuilderScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_selectedIndex],
      bottomNavigationBar: StreamBuilder<int>(
        stream: FriendService.getPendingRequestCount(),
        builder: (context, snapshot) {
          final pendingCount = snapshot.data ?? 0;
          return NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.house),
                label: 'Dashboard',
              ),
              const NavigationDestination(
                icon: Icon(Icons.list),
                label: 'Lists',
              ),
              const NavigationDestination(
                icon: Icon(Icons.lightbulb),
                label: 'List Builder',
              ),
              NavigationDestination(
                icon: Stack(
                  children: [
                    const Icon(Icons.person),
                    if (pendingCount > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            pendingCount.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                label: 'Profile',
              ),
            ],
          );
        },
      ),
    );
  }
}
