import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/water_intake_model.dart';

class WaterTrackerScreen extends StatefulWidget {
  final String token;

  const WaterTrackerScreen({
    super.key,
    required this.token,
  });

  @override
  State<WaterTrackerScreen> createState() => _WaterTrackerScreenState();
}

class _WaterTrackerScreenState extends State<WaterTrackerScreen> {
  @override
  void initState() {
    super.initState();
    // Initialize water intake data
    Provider.of<WaterIntakeModel>(context, listen: false)
        .fetchTodayIntake(widget.token);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Hydration Tracker")),
      body: Consumer<WaterIntakeModel>(
        builder: (context, model, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text("Today's Water Intake", style: TextStyle(fontSize: 20)),
              Text(
                "${model.glasses} / 8 glasses",
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              LinearProgressIndicator(
                value: model.glasses / 8,
                backgroundColor: Colors.grey[300],
                color: Colors.blue,
              ),
              const SizedBox(height: 40),
              FloatingActionButton(
                onPressed: () => model.addGlass(widget.token),
                child: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ),
    );
  }
}