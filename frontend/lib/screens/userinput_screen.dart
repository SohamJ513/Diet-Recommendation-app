import 'package:flutter/material.dart';
import 'package:my_first_flutter_project/services/api_service.dart';
import 'package:provider/provider.dart';

class UserInputScreen extends StatefulWidget {
  final String token;
  final int? age;
  final double? weight;
  final double? height;
  final String? activityStatus;
  final List<String>? medicalConditions;
  final void Function(Map<String, dynamic>)? onInputSaved;

  const UserInputScreen({
    Key? key,
    required this.token,
    this.age,
    this.weight,
    this.height,
    this.activityStatus,
    this.medicalConditions,
    this.onInputSaved,
  }) : super(key: key);

  @override
  State<UserInputScreen> createState() => _UserInputScreenState();
}

class _UserInputScreenState extends State<UserInputScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageController = TextEditingController();
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();

  static const Map<String, String> _activityLevels = {
    'Sedentary': 'Sedentary',
    'Lightly Active': 'Lightly Active',
    'Moderate': 'Moderately Active',
    'Active': 'Very Active',
    'Very Active': 'Very Active',
    'Highly Active': 'Extra Active'
  };
  String _selectedActivity = _activityLevels.keys.first;

  static const _medicalConditions = [
    "Diabetes",
    "Hypertension",
    "Thyroid",
    "Heart Disease",
    "Obesity",
    "None"
  ];
  final List<String> _selectedMedicalConditions = ["None"];

  var _isLoading = false;
  var _isUpdateMode = false;
  double? _bmiValue;
  String? _bmiCategory;

  @override
  void initState() {
    super.initState();
    _initializeForm();
  }

  void _initializeForm() {
    _isUpdateMode = widget.age != null ||
        widget.weight != null ||
        widget.height != null;

    _ageController.text = widget.age?.toString() ?? '';
    _weightController.text = widget.weight?.toString() ?? '';
    _heightController.text = widget.height?.toString() ?? '';

    _selectedActivity = widget.activityStatus != null
        ? _activityLevels.keys.firstWhere(
            (key) => _activityLevels[key] == widget.activityStatus,
        orElse: () => _activityLevels.keys.first)
        : _activityLevels.keys.first;

    _selectedMedicalConditions
      ..clear()
      ..addAll(widget.medicalConditions ?? ["None"]);

    _calculateBMI();
  }

  void _calculateBMI() {
    final weight = double.tryParse(_weightController.text);
    final height = double.tryParse(_heightController.text);

    if (weight != null && height != null && height > 0) {
      setState(() {
        _bmiValue = weight / ((height / 100) * (height / 100));
        if (_bmiValue! < 18.5) {
          _bmiCategory = 'Underweight';
        } else if (_bmiValue! < 25) {
          _bmiCategory = 'Normal weight';
        } else if (_bmiValue! < 30) {
          _bmiCategory = 'Overweight';
        } else {
          _bmiCategory = 'Obese';
        }
      });
    } else {
      setState(() {
        _bmiValue = null;
        _bmiCategory = null;
      });
    }
  }

  @override
  void dispose() {
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  Future<void> _submitUserInput() async {
    if (!_formKey.currentState!.validate()) return;

    final age = int.tryParse(_ageController.text) ?? 0;
    final weight = double.tryParse(_weightController.text) ?? 0.0;
    final height = double.tryParse(_heightController.text) ?? 0.0;

    if (age <= 0 || weight <= 0 || height <= 0) {
      _showErrorSnackbar('Please enter valid values');
      return;
    }

    final userInput = {
      "age": age,
      "weight": weight,
      "height": height,
      "activity_status": _activityLevels[_selectedActivity]!,
      "medical_conditions": _selectedMedicalConditions.contains("None")
          ? []
          : _selectedMedicalConditions.where((c) => c != "None").toList(),
    };

    setState(() => _isLoading = true);

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final recommendations = await apiService.generateMealPlan(
        token: widget.token,
        days: 1,
        mealsPerDay: 3,
        age: age,
        weight: weight,
        height: height,
        activityStatus: _activityLevels[_selectedActivity]!,
        medicalConditions: _selectedMedicalConditions.contains("None")
            ? []
            : _selectedMedicalConditions.where((c) => c != "None").toList(),
      );

      if (widget.onInputSaved != null) {
        widget.onInputSaved!(userInput);
        Navigator.pop(context);
      } else {
        Navigator.pushReplacementNamed(
          context,
          '/home',
          arguments: {
            'token': widget.token,
            ...userInput,
            'recommendations': recommendations,
          },
        );
      }
    } catch (e) {
      _showErrorSnackbar('Failed to get recommendations: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isUpdateMode ? "Update Details" : "Enter Details"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _ageController,
                decoration: const InputDecoration(labelText: "Age"),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Required';
                  final num = int.tryParse(value);
                  if (num == null) return 'Invalid number';
                  if (num <= 0) return 'Must be positive';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _weightController,
                decoration: const InputDecoration(labelText: "Weight (kg)"),
                keyboardType: TextInputType.number,
                onChanged: (value) => _calculateBMI(),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Required';
                  final num = double.tryParse(value);
                  if (num == null) return 'Invalid number';
                  if (num <= 0) return 'Must be positive';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _heightController,
                decoration: const InputDecoration(labelText: "Height (cm)"),
                keyboardType: TextInputType.number,
                onChanged: (value) => _calculateBMI(),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Required';
                  final num = double.tryParse(value);
                  if (num == null) return 'Invalid number';
                  if (num <= 0) return 'Must be positive';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              if (_bmiValue != null) Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('BMI: ${_bmiValue!.toStringAsFixed(1)}',
                          style: const TextStyle(fontSize: 18)),
                      Text(_bmiCategory!,
                          style: TextStyle(
                            fontSize: 16,
                            color: _bmiCategory == 'Normal weight'
                                ? Colors.green
                                : Colors.orange,
                          )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedActivity,
                decoration: const InputDecoration(labelText: "Activity Level"),
                items: _activityLevels.keys.map((level) {
                  return DropdownMenuItem<String>(
                    value: level,
                    child: Text(level),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _selectedActivity = value);
                },
              ),
              const SizedBox(height: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Medical Conditions", style: TextStyle(fontSize: 16)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _medicalConditions.map((condition) {
                      final isSelected = _selectedMedicalConditions.contains(condition);
                      return FilterChip(
                        label: Text(condition),
                        selected: isSelected,
                        onSelected: (selected) => setState(() {
                          if (condition == "None") {
                            _selectedMedicalConditions
                              ..clear()
                              ..add("None");
                          } else {
                            _selectedMedicalConditions.remove("None");
                            if (selected) {
                              _selectedMedicalConditions.add(condition);
                            } else {
                              _selectedMedicalConditions.remove(condition);
                              if (_selectedMedicalConditions.isEmpty) {
                                _selectedMedicalConditions.add("None");
                              }
                            }
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _isLoading ? null : _submitUserInput,
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : Text(_isUpdateMode ? "Update Details" : "Get Recommendations"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}