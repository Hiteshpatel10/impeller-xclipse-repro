// Minimal repro: a plain scrolling list of cards under a gradient header.
// No blur, no images, no plugins. Run in profile mode and swipe up and down.
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: ReproPage()));

class ReproPage extends StatelessWidget {
  const ReproPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 220,
                backgroundColor: const Color(0xFF1A237E),
                flexibleSpace: const FlexibleSpaceBar(
                  title: Text('Dashboard'),
                  background: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF1A237E),
                          Color(0xFF1A237E),
                          Color(0xFFF5F5F5),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: 60,
                itemBuilder: (context, i) => Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        CircleAvatar(child: Text('${i % 100}')),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Item $i',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const Text('Some secondary text for this row'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          // One translucent overlay = one saveLayer per frame, as in the app
          // where the stalls were measured inside Canvas::saveLayer.
          const Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.9,
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Translucent overlay (Opacity → saveLayer)'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
