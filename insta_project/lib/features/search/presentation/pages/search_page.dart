import 'package:flutter/material.dart';

import '../../../../core/data/mock_data.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../../shared/widgets/asset_image_grid.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final exploreImages = MockData.exploreImages;

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSizes.md2),
                child: Semantics(
                  textField: true,
                  label: 'Search input',
                  hint: 'Type to search accounts or posts',
                  child: const TextField(
                    decoration: InputDecoration(
                      hintText: 'Search',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: AssetImageGrid(
                  imagePaths: exploreImages,
                  itemCount: 30,
                  semanticLabelBuilder: (index) => 'Explore post ${index + 1}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
