import 'package:flutter/material.dart';
import 'package:my_first_flutter_project/services/api_service.dart';
import 'package:provider/provider.dart';

class MealPlanScreen extends StatefulWidget {
  final String token;
  final int age;
  final double weight;
  final double height;
  final String activityStatus;
  final List<String> medicalConditions;

  const MealPlanScreen({
    Key? key,
    required this.token,
    required this.age,
    required this.weight,
    required this.height,
    required this.activityStatus,
    required this.medicalConditions,
  }) : super(key: key);

  @override
  State<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends State<MealPlanScreen> {
  Future<List<Map<String, dynamic>>>? _mealPlanFuture;
  var _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _mealPlanFuture = _loadMealPlan();
  }

  Future<List<Map<String, dynamic>>> _loadMealPlan() async {
    if (mounted) {
      setState(() => _isRefreshing = true);
    }

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      return await apiService.generateMealPlan(
        token: widget.token,
        days: 7,
        mealsPerDay: 3,
        age: widget.age,
        weight: widget.weight,
        height: widget.height,
        activityStatus: widget.activityStatus,
        medicalConditions: widget.medicalConditions,
      );
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Widget _buildMealItem(Map<String, dynamic> meal) {
    return ListTile(
      leading: const Icon(Icons.restaurant),
      title: Text(meal['food_name']?.toString() ?? 'Unknown Meal'),
      subtitle: Text('${_formatNumber(meal['energy_kcal'])} kcal'),
      trailing: IconButton(
        icon: const Icon(Icons.info_outline),
        onPressed: () => _showMealDetails(meal),
      ),
    );
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    if (value is num) return value.toStringAsFixed(1);
    if (value is String) {
      final numValue = num.tryParse(value);
      return numValue?.toStringAsFixed(1) ?? '0';
    }
    return '0';
  }

  void _showMealDetails(Map<String, dynamic> meal) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meal['food_name']?.toString() ?? 'Meal Details',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              _buildNutrientRow('Calories', '${_formatNumber(meal['energy_kcal'])} kcal'),
              const Divider(),
              // Since nutritional data isn't available in API response
              _buildMissingNutrientsMessage(),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMissingNutrientsMessage() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8.0),
      child: Text(
        'Detailed nutritional information not available',
        style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
      ),
    );
  }

  Widget _buildNutrientRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meal Plan'),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const CircularProgressIndicator()
                : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : () {
              setState(() {
                _mealPlanFuture = _loadMealPlan();
              });
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() {
            _mealPlanFuture = _loadMealPlan();
          });
        },
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _mealPlanFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !_isRefreshing) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(
                      'Failed to load meal plan',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _mealPlanFuture = _loadMealPlan();
                        });
                      },
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              );
            }

            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.fastfood, size: 48, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text(
                      'No meal plan available',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _mealPlanFuture = _loadMealPlan();
                        });
                      },
                      child: const Text('Refresh'),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              itemCount: snapshot.data!.length,
              itemBuilder: (context, index) {
                final day = snapshot.data![index];
                return Card(
                  margin: const EdgeInsets.all(8.0),
                  child: ExpansionTile(
                    title: Text('Day ${day['day']}'),
                    subtitle: Text('${day['meals']?.length ?? 0} meals'),
                    children: [
                      ...(day['meals'] as List<dynamic>).map((meal) => _buildMealItem(meal)),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}