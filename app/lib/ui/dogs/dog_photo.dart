import 'package:material_ui/material_ui.dart';

const double _cornerDivisor = 8;
const double _placeholderDivisor = 2;

class DogPhoto extends StatelessWidget {
  const DogPhoto({super.key, required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(Icons.pets, size: size / _placeholderDivisor);
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / _cornerDivisor),
        child: url == null
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                child: Center(child: placeholder),
              )
            : Image.network(
                url!,
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (context, error, stackTrace) => placeholder,
              ),
      ),
    );
  }
}
