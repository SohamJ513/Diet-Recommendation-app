class BMIUtils {
  static double calculateBMI(double weight, double height) {
    return weight / ((height / 100) * (height / 100));
  }

  static String getBMICategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25) return 'Normal weight';
    if (bmi < 30) return 'Overweight';
    return 'Obese';
  }

  static String getBMIAdvice(double bmi) {
    if (bmi < 18.5) return 'You may need to gain weight. Consider increasing calorie intake.';
    if (bmi < 25) return 'Maintain your current healthy weight.';
    if (bmi < 30) return 'Consider moderate weight loss through diet and exercise.';
    return 'Consult a healthcare provider for weight management strategies.';
  }
}