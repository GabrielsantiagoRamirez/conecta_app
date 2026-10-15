import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/ciervo_chip_tag.dart';
import '../../data/product_categories_repository.dart';
import '../../domain/entities/product_category.dart';
import '../bloc/product_subcategory_bloc.dart';

class ProductSubcategoryFilters extends StatelessWidget {
  const ProductSubcategoryFilters({
    required this.businessCategoryId,
    this.onSelected,
    super.key,
  });

  final int businessCategoryId;
  final ValueChanged<ProductCategory?>? onSelected;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductSubcategoryBloc(getIt<ProductCategoriesRepository>())
        ..add(ProductSubcategoryLoad(businessCategoryId)),
      child: _ProductSubcategoryFiltersView(
        businessCategoryId: businessCategoryId,
        onSelected: onSelected,
      ),
    );
  }
}

class _ProductSubcategoryFiltersView extends StatefulWidget {
  const _ProductSubcategoryFiltersView({
    required this.businessCategoryId,
    required this.onSelected,
  });

  final int businessCategoryId;
  final ValueChanged<ProductCategory?>? onSelected;

  @override
  State<_ProductSubcategoryFiltersView> createState() =>
      _ProductSubcategoryFiltersViewState();
}

class _ProductSubcategoryFiltersViewState
    extends State<_ProductSubcategoryFiltersView> {
  ProductCategory? _selected;

  @override
  void didUpdateWidget(covariant _ProductSubcategoryFiltersView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.businessCategoryId != widget.businessCategoryId) {
      _selected = null;
      context.read<ProductSubcategoryBloc>().add(
        ProductSubcategoryLoad(widget.businessCategoryId),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductSubcategoryBloc, ProductSubcategoryState>(
      builder: (context, state) {
        final categories = state.categories;
        if (state.loading || categories.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Filtrar productos y servicios',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  CiervoChipTag(
                    label: 'Todos',
                    selected: _selected == null,
                    onSelected: (_) => _select(null),
                  ),
                  ...categories.map(
                    (category) => CiervoChipTag(
                      label: category.name.isEmpty
                          ? category.code
                          : category.name,
                      selected: _selected?.id == category.id,
                      onSelected: (_) => _select(category),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _select(ProductCategory? category) {
    setState(() => _selected = category);
    widget.onSelected?.call(category);
  }
}
