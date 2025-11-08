import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:my_first_flutter_project/screens/login_screen.dart';
import 'package:my_first_flutter_project/screens/signup_screen.dart';
import 'package:my_first_flutter_project/screens/userinput_screen.dart';
import 'package:my_first_flutter_project/screens/meal_plan_screen.dart';
import 'package:my_first_flutter_project/screens/water_tracker_screen.dart';
import 'package:my_first_flutter_project/services/api_service.dart';
import 'package:my_first_flutter_project/models/water_intake_model.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        Provider(create: (_) => ApiService()),
        ChangeNotifierProvider(create: (_) => WaterIntakeModel()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.green,
        textTheme: GoogleFonts.poppinsTextTheme(ThemeData.light().textTheme),
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
      },
      onGenerateRoute: (settings) {
        final args = settings.arguments;

        final Map<String, dynamic>? data = switch (args) {
          Map<String, dynamic>() => args,
          LinkedHashMap() => Map<String, dynamic>.from(args),
          String() => {'token': args}, // Handle token passed directly
          _ => null,
        };

        switch (settings.name) {
          case '/home':
            if (data == null || data['token'] == null || data['age'] == null) {
              return MaterialPageRoute(builder: (_) => const LoginScreen());
            }
            return MaterialPageRoute(
              builder: (_) => HomeScreen(
                token: data['token'] as String,
                age: data['age'] as int,
                weight: (data['weight'] as num).toDouble(),
                height: (data['height'] as num).toDouble(),
                activityStatus: data['activity_status'] as String,
                medicalConditions: List<String>.from(data['medical_conditions'] ?? []),
              ),
            );

          case '/userinput':
            return MaterialPageRoute(
              builder: (_) => UserInputScreen(
                token: data?['token'] as String? ?? '',
                age: data?['age'] as int?,
                weight: (data?['weight'] as num?)?.toDouble(),
                height: (data?['height'] as num?)?.toDouble(),
                activityStatus: data?['activity_status'] as String?,
                medicalConditions: data?['medical_conditions'] is List
                    ? List<String>.from(data?['medical_conditions'])
                    : null,
                onInputSaved: data?['onInputSaved'] as void Function(Map<String, dynamic>)?,
              ),
            );

          case '/mealplan':
            return MaterialPageRoute(
              builder: (_) => MealPlanScreen(
                token: data?['token'] as String? ?? '',
                age: data?['age'] as int? ?? 25,
                weight: (data?['weight'] as num?)?.toDouble() ?? 60.0,
                height: (data?['height'] as num?)?.toDouble() ?? 170.0,
                activityStatus: data?['activity_status'] as String? ?? 'Sedentary',
                medicalConditions: data?['medical_conditions'] is List
                    ? List<String>.from(data?['medical_conditions'])
                    : [],
              ),
            );

          case '/water-tracker':
            return MaterialPageRoute(
              builder: (_) => WaterTrackerScreen(
                token: data?['token'] as String? ?? '',
              ),
            );

          default:
            return MaterialPageRoute(builder: (_) => const LoginScreen());
        }
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  final String token;
  final int age;
  final double weight;
  final double height;
  final String activityStatus;
  final List<String> medicalConditions;

  const HomeScreen({
    Key? key,
    required this.token,
    required this.age,
    required this.weight,
    required this.height,
    required this.activityStatus,
    required this.medicalConditions,
  }) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Map<String, dynamic>>> _recommendationsFuture;
  int _selectedIndex = 0;
  final _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _loadRecommendations();
    _initializeWaterTracker();
  }

  // Calculate BMI
  double get _bmi => widget.weight / ((widget.height / 100) * (widget.height / 100));

  // Get BMI category
  String get _bmiCategory {
    if (_bmi < 18.5) return 'Underweight';
    if (_bmi < 25) return 'Normal weight';
    if (_bmi < 30) return 'Overweight';
    return 'Obese';
  }

  // Get BMI color
  Color get _bmiColor {
    if (_bmi < 18.5) return Colors.blue;
    if (_bmi < 25) return Colors.green;
    if (_bmi < 30) return Colors.orange;
    return Colors.red;
  }

  Future<void> _initializeWaterTracker() async {
    final waterModel = Provider.of<WaterIntakeModel>(context, listen: false);
    await waterModel.fetchTodayIntake(widget.token);
  }

  Future<void> _loadRecommendations() async {
    setState(() {
      _recommendationsFuture = _apiService.generateMealPlan(
        token: widget.token,
        days: 1,
        mealsPerDay: 7,
        age: widget.age,
        weight: widget.weight,
        height: widget.height,
        activityStatus: widget.activityStatus,
        medicalConditions: widget.medicalConditions,
      );
    });
  }

  void _onBottomNavTapped(int index) {
    if (index == 1) {
      Navigator.pushNamed(
        context,
        '/userinput',
        arguments: {
          'token': widget.token,
          'age': widget.age,
          'weight': widget.weight,
          'height': widget.height,
          'activity_status': widget.activityStatus,
          'medical_conditions': widget.medicalConditions,
          'onInputSaved': (updatedData) {
            if (mounted) {
              Navigator.pushReplacementNamed(
                context,
                '/home',
                arguments: {
                  'token': widget.token,
                  ...updatedData,
                },
              );
            }
          },
        },
      );
    }
    setState(() => _selectedIndex = index);
  }

  Future<void> _logout() async {
    await _apiService.logout();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalized Diet Plan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.water_drop),
            onPressed: () => Navigator.pushNamed(
              context,
              '/water-tracker',
              arguments: widget.token,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () => Navigator.pushNamed(
              context,
              '/mealplan',
              arguments: {
                'token': widget.token,
                'age': widget.age,
                'weight': widget.weight,
                'height': widget.height,
                'activity_status': widget.activityStatus,
                'medical_conditions': widget.medicalConditions,
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadRecommendations,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onBottomNavTapped,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // BMI Display Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Your Health Metrics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('BMI: ${_bmi.toStringAsFixed(1)}',
                              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _bmiColor)),
                          Text(_bmiCategory, style: TextStyle(color: _bmiColor)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Age: ${widget.age}', style: const TextStyle(fontSize: 16)),
                          Text('Height: ${widget.height.toStringAsFixed(1)} cm', style: const TextStyle(fontSize: 16)),
                          Text('Weight: ${widget.weight.toStringAsFixed(1)} kg', style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Water Tracker
          Consumer<WaterIntakeModel>(
            builder: (context, waterModel, _) => Card(
              child: ListTile(
                leading: const Icon(Icons.water_drop, color: Colors.blue),
                title: const Text('Today\'s Water Intake'),
                subtitle: LinearProgressIndicator(
                  value: waterModel.glasses / 8,
                  backgroundColor: Colors.grey[200],
                  color: Colors.blue,
                ),
                trailing: Text('${waterModel.glasses}/8 glasses'),
                onTap: () => Navigator.pushNamed(
                  context,
                  '/water-tracker',
                  arguments: widget.token,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Your Recommendations',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _recommendationsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('No recommendations available'));
                }

                return RefreshIndicator(
                  onRefresh: _loadRecommendations,
                  child: ListView.builder(
                    itemCount: snapshot.data!.length,
                    itemBuilder: (context, index) {
                      final dayPlan = snapshot.data![index];
                      return Column(
                        children: [
                          ...dayPlan['meals'].map<Widget>((meal) => Card(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            child: ListTile(
                              title: Text(meal['food_name'] ?? 'Unknown'),
                              subtitle: Text(
                                '${meal['energy_kcal']?.toStringAsFixed(1) ?? '0'} kcal',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.thumb_up),
                                    color: Colors.green,
                                    onPressed: () => _sendFeedback(meal['food_name'], true),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.thumb_down),
                                    color: Colors.red,
                                    onPressed: () => _sendFeedback(meal['food_name'], false),
                                  ),
                                ],
                              ),
                            ),
                          )),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendFeedback(String foodName, bool liked) async {
    try {
      await _apiService.submitFeedback(
        token: widget.token,
        foodName: foodName,
        liked: liked,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Feedback submitted!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to submit feedback'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}