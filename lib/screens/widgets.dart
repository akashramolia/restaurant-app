import 'package:material_ui/material_ui.dart';

import '../core/api.dart';

/// Veg / non-veg / egg dot, as printed on Indian menus.
class FoodDot extends StatelessWidget {
  const FoodDot(this.type, {super.key});

  final String type;

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      'veg' => Colors.green,
      'egg' => Colors.amber.shade700,
      _ => Colors.red,
    };
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(border: Border.all(color: color, width: 1.5)),
      alignment: Alignment.center,
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

void showError(BuildContext context, Object e) {
  final msg = e is ApiException
      ? e.message
      : (e is String ? e : 'Something went wrong. Please try again.');
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
  );
}

void showOk(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

/// Loading / error / empty states around a list that can be pulled to refresh.
class Loader extends StatelessWidget {
  const Loader({
    super.key,
    required this.loading,
    this.error,
    required this.onRetry,
    required this.child,
  });

  final bool loading;
  final Object? error;
  final VoidCallback onRetry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error is ApiException
                    ? (error as ApiException).message
                    : 'Could not load.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    return child;
  }
}
