import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/category.dart';
import '../repositories/category_repository.dart';
import '../theme/app_dimensions.dart';

enum CategoryOption { edit, merge, delete, pin, view }

/// Displays a Material 3 modal bottom sheet with options to Pin/Unpin, Edit, Merge, or Delete a category.
Future<CategoryOption?> showCategoryOptionsBottomSheet({
  required BuildContext context,
  required Category category,
  required int transactionCount,
}) async {
  HapticFeedback.mediumImpact();
  final result = await showModalBottomSheet<CategoryOption>(
    context: context,
    showDragHandle: true,
    builder: (context) => CategoryOptionsBottomSheet(
      category: category,
      transactionCount: transactionCount,
    ),
  );
  HapticFeedback.lightImpact();
  return result;
}

class CategoryOptionsBottomSheet extends StatelessWidget {
  final Category category;
  final int transactionCount;

  const CategoryOptionsBottomSheet({
    super.key,
    required this.category,
    required this.transactionCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final bool canDelete = transactionCount == 0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppDimensions.spacingMd),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.spacingLg,
                vertical: AppDimensions.spacingSm,
              ),
              child: Text(
                category.name,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingSm),
            ListTile(
              leading: Icon(
                category.isPinned ? Icons.push_pin_outlined : Icons.push_pin,
              ),
              title: Text(
                category.isPinned ? 'Unpin category' : 'Pin category',
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () async {
                await CategoryRepository.updateCategory(
                  category.copyWith(isPinned: !category.isPinned),
                );
                if (context.mounted) {
                  Navigator.pop(context, CategoryOption.pin);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: Text(
                'Edit',
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () {
                Navigator.pop(context, CategoryOption.edit);
              },
            ),
            ListTile(
              leading: const Icon(Icons.merge_type),
              title: Text(
                'Merge',
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () {
                Navigator.pop(context, CategoryOption.merge);
              },
            ),
            ListTile(
              enabled: canDelete,
              leading: Icon(
                Icons.delete,
                color: canDelete ? colorScheme.error : null,
              ),
              title: Text(
                canDelete ? 'Delete' : 'Delete (Disabled)',
                style: textTheme.bodyLarge?.copyWith(
                  color: canDelete ? colorScheme.error : null,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: canDelete
                  ? () {
                      Navigator.pop(context, CategoryOption.delete);
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
